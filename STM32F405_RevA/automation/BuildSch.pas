{ Captures STM32F405_RevA.SchDoc from the electrical contract in the master prompt
  (net assignments are written out per pin below, not read from the kit CSV).
  Units: mils. Parts are placed from the project SchLib; every connection is a real
  wire, net label, power port or pin-to-wire vertex. Re-runnable: clears the sheet first. }
var
  LogSL : TStringList;
  Sch   : ISch_Document;
  Refs  : TStringList;
  Comps : TInterfaceList;
  Errs  : Integer;
  HX, HY, DX, DY : Integer;

const
  BASE   = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';
  LOGF   = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_sch.txt';
  SCHLIB = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchLib';
  SCHDOC = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchDoc';
  SHX    = -200;
  SHY    = -600;

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

function M(V : Integer) : Integer;
begin
  Result := MilsToCoord(V);
end;

{ sheet offset: drawing is planned in a fixed frame and placed shifted so it sits inside the A3 border }
function PX(V : Integer) : Integer;
begin
  Result := MilsToCoord(V + SHX);
end;

function PY(V : Integer) : Integer;
begin
  Result := MilsToCoord(V + SHY);
end;

function Mil(V : Integer) : Integer;
begin
  Result := Round(CoordToMils(V));
end;

{ ---------- primitives ---------- }

procedure Reg(O : ISch_GraphicalObject);
begin
  Sch.RegisterSchObjectInContainer(O);
  SchServer.RobotManager.SendMessage(Sch.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, O.I_ObjectAddress);
end;

{ polyline wire from a list 'x,y x,y x,y' }
procedure W(Pts : String);
var Wr : ISch_Wire; SL : TStringList; I, P, X, Y : Integer; T : String;
begin
  SL := TStringList.Create;
  SL.Delimiter := ' ';
  SL.DelimitedText := Pts;
  Wr := SchServer.SchObjectFactory(eWire, eCreate_GlobalCopy);
  for I := 0 to SL.Count - 1 do
  begin
    T := SL[I];
    P := Pos(',', T);
    X := StrToInt(Copy(T, 1, P - 1));
    Y := StrToInt(Copy(T, P + 1, Length(T)));
    if I = 0 then Wr.Location := Point(PX(X), PY(Y));
    Wr.InsertVertex := I + 1;
    Wr.SetState_Vertex(I + 1, Point(PX(X), PY(Y)));
  end;
  Wr.LineWidth := eSmall;
  Reg(Wr);
  SL.Free;
end;

procedure W2(X1, Y1, X2, Y2 : Integer);
begin
  W(IntToStr(X1) + ',' + IntToStr(Y1) + ' ' + IntToStr(X2) + ',' + IntToStr(Y2));
end;

procedure NetLbl(X, Y : Integer; T : String);
var N : ISch_NetLabel;
begin
  N := SchServer.SchObjectFactory(eNetLabel, eCreate_GlobalCopy);
  N.Location := Point(PX(X), PY(Y));
  N.Text := T;
  N.Orientation := eRotate0;
  Reg(N);
end;

procedure Port(X, Y : Integer; Net : String);
var P : ISch_PowerObject;
begin
  P := SchServer.SchObjectFactory(ePowerObject, eCreate_GlobalCopy);
  P.Location := Point(PX(X), PY(Y));
  P.Text := Net;
  P.ShowNetName := True;
  if Net = 'GND' then
  begin
    P.Style := ePowerGndPower;
    P.Orientation := eRotate270;
  end
  else
  begin
    P.Style := ePowerBar;
    P.Orientation := eRotate90;
  end;
  Reg(P);
end;

procedure NoErc(X, Y : Integer);
var N : ISch_NoERC;
begin
  N := SchServer.SchObjectFactory(eNoERC, eCreate_GlobalCopy);
  N.Location := Point(PX(X), PY(Y));
  Reg(N);
end;

procedure Txt(X, Y : Integer; T : String);
var Lb : ISch_Label;
begin
  Lb := SchServer.SchObjectFactory(eLabel, eCreate_GlobalCopy);
  Lb.Location := Point(PX(X), PY(Y));
  Lb.Text := T;
  Reg(Lb);
end;

{ ---------- components ---------- }

procedure AddPrm(Cp : ISch_Component; Nm, Val : String);
var P : ISch_Parameter;
begin
  P := SchServer.SchObjectFactory(eParameter, eCreate_Default);
  P.Name := Nm;
  P.Text := Val;
  P.IsHidden := True;
  P.Location := Cp.Location;
  Cp.AddSchObject(P);
  SchServer.RobotManager.SendMessage(Cp.I_ObjectAddress, c_BroadCast, SCHM_PrimitiveRegistration, P.I_ObjectAddress);
end;

function Place(LibRef, Des : String; X, Y, Rot : Integer; Cmt : String) : ISch_Component;
var Cp : ISch_Component;
begin
  Cp := nil;
  Sch.PlaceSchComponent(SCHLIB, LibRef, Cp);
  if Cp = nil then begin L('ERROR place ' + Des + ' ' + LibRef); Inc(Errs); Result := nil; exit; end;
  Cp.MoveToXY(PX(X), PY(Y));
  if Rot = 90 then Cp.Orientation := eRotate90;
  if Rot = 180 then Cp.Orientation := eRotate180;
  if Rot = 270 then Cp.Orientation := eRotate270;
  Cp.Designator.Text := Des;
  if Cmt <> '' then Cp.Comment.Text := Cmt;
  Refs.Add(Des);
  Comps.Add(Cp);
  Result := Cp;
end;

function Part(Des : String) : ISch_Component;
var I : Integer;
begin
  Result := nil;
  I := Refs.IndexOf(Des);
  if I >= 0 then Result := Comps.Items[I];
end;

function FindPin(Des, PinDes : String) : ISch_Pin;
var Cp : ISch_Component; It : ISch_Iterator; O : ISch_Pin;
begin
  Result := nil;
  Cp := Part(Des);
  if Cp = nil then exit;
  It := Cp.SchIterator_Create;
  It.AddFilter_ObjectSet(MkSet(ePin));
  O := It.FirstSchObject;
  while O <> nil do
  begin
    if O.Designator = PinDes then Result := O;
    O := It.NextSchObject;
  end;
  Cp.SchIterator_Destroy(It);
end;

{ hot spot (mils) and outward direction of a placed pin: globals HX, HY, DX, DY }

function Hot(Des, PinDes : String) : Boolean;
var P : ISch_Pin; Ln_ : Integer;
begin
  Result := False;
  P := FindPin(Des, PinDes);
  if P = nil then begin L('ERROR no pin ' + Des + '.' + PinDes); Inc(Errs); exit; end;
  DX := 0; DY := 0;
  if P.Orientation = eRotate0 then DX := 1;
  if P.Orientation = eRotate90 then DY := 1;
  if P.Orientation = eRotate180 then DX := -1;
  if P.Orientation = eRotate270 then DY := -1;
  Ln_ := Mil(P.PinLength);
  HX := Mil(P.Location.X) + DX * Ln_ - SHX;
  HY := Mil(P.Location.Y) + DY * Ln_ - SHY;
  Result := True;
end;

{ check a planned coordinate against the real hot spot }
procedure At(Des, PinDes : String; X, Y : Integer);
begin
  if Hot(Des, PinDes) then
    if (HX <> X) or (HY <> Y) then
    begin
      L('MISMATCH ' + Des + '.' + PinDes + ' planned ' + IntToStr(X) + ',' + IntToStr(Y) + ' actual ' + IntToStr(HX) + ',' + IntToStr(HY));
      Inc(Errs);
    end;
end;

{ straight stub outward from the pin, net label on it }
procedure StubLbl(Des, PinDes : String; Len : Integer; Net : String);
var EX, EY : Integer;
begin
  if not Hot(Des, PinDes) then exit;
  EX := HX + DX * Len; EY := HY + DY * Len;
  W2(HX, HY, EX, EY);
  if DX = 1 then NetLbl(HX + 100, HY, Net)
  else if DX = -1 then NetLbl(EX + 50, EY, Net)
  else NetLbl(EX, EY, Net);
end;

{ straight stub outward from the pin, power port at its end }
procedure StubPort(Des, PinDes : String; Len : Integer; Net : String);
begin
  if not Hot(Des, PinDes) then exit;
  W2(HX, HY, HX + DX * Len, HY + DY * Len);
  Port(HX + DX * Len, HY + DY * Len, Net);
end;

procedure PinNC(Des, PinDes : String);
begin
  if Hot(Des, PinDes) then NoErc(HX, HY);
end;

procedure Passive(Cp : ISch_Component; Val, Mpn, Status, Note : String);
begin
  if Cp = nil then exit;
  AddPrm(Cp, 'Value', Val);
  AddPrm(Cp, 'Manufacturer Part Number', Mpn);
  AddPrm(Cp, 'Status', Status);
  AddPrm(Cp, 'Note', Note);
end;

procedure Active(Cp : ISch_Component; Status, Note : String);
begin
  if Cp = nil then exit;
  AddPrm(Cp, 'Status', Status);
  AddPrm(Cp, 'Note', Note);
end;

{ ---------- sheet ---------- }

procedure ClearSheet;
var It : ISch_Iterator; O : ISch_GraphicalObject; Lst : TInterfaceList; I : Integer;
begin
  Lst := TInterfaceList.Create;
  It := Sch.SchIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eSchComponent, eWire, eNetLabel, ePowerObject, eNoERC, eLabel, eJunction, eLine, eRectangle, eNote, eTextFrame, eBus, ePort));
  O := It.FirstSchObject;
  while O <> nil do begin Lst.Add(O); O := It.NextSchObject; end;
  Sch.SchIterator_Destroy(It);
  for I := 0 to Lst.Count - 1 do Sch.RemoveSchObject(Lst.Items[I]);
  L('cleared ' + IntToStr(Lst.Count) + ' objects');
end;

procedure PowerSection;
var Cp : ISch_Component; X : Integer;
begin
  Txt(600, 11400, 'Niketh Nallamolu  |  STM32F405 Control Board  |  Rev A  |  Sheet 1 of 1');
  Txt(600, 11240, 'USB-C POWER INPUT (power only, no USB data)');
  Txt(4600, 11240, '3.3 V LDO (AP2112K-3.3)');
  { J1 USB-C }
  Cp := Place('USB4125-GF-A-0190', 'J1', 600, 10900, 0, 'USB4125-GF-A-0190');
  Active(Cp, 'CANDIDATE', 'Check 1.90 mm stakes, slots, board thickness, overhang, cable access');
  At('J1', 'A9', 1800, 10800); At('J1', 'B9', 1800, 10700); At('J1', 'A5', 1800, 10600);
  At('J1', 'B5', 1800, 10500); At('J1', 'A12', 1800, 10400); At('J1', 'B12', 1800, 10300);
  At('J1', 'SH1', 800, 9900); At('J1', 'SH4', 1400, 9900);
  W('1800,10800 2100,10800');
  W('1800,10700 2100,10700 2100,10800 2100,11000');
  Port(2100, 11000, 'VBUS_5V');
  W('1800,10600 3000,10600'); NetLbl(2200, 10600, 'CC1');
  W('1800,10500 2600,10500'); NetLbl(2200, 10500, 'CC2');
  W('1800,10400 2100,10400 2100,10300 2100,10100');
  W('1800,10300 2100,10300');
  Port(2100, 10100, 'GND');
  for X := 0 to 3 do W2(800 + 200 * X, 9900, 800 + 200 * X, 9700);
  W('800,9700 1000,9700 1200,9700 1400,9700 1600,9700');
  Port(1600, 9700, 'GND');
  Txt(600, 9180, 'Shell stakes SH1-SH4 to GND. CC1 and CC2 each have their own 5.1k Rd, never joined.');
  { CC pull-downs }
  Cp := Place('R_0603', 'R1', 3000, 10300, 0, '5.1k');
  Passive(Cp, '5.1 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'Independent CC1 Rd');
  Cp := Place('R_0603', 'R2', 2600, 10200, 0, '5.1k');
  Passive(Cp, '5.1 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'Independent CC2 Rd');
  At('R1', '1', 3000, 10600); At('R2', '1', 2600, 10500);
  StubPort('R1', '2', 200, 'GND');
  StubPort('R2', '2', 100, 'GND');
  { LDO }
  Cp := Place('C_1206', 'C1', 3600, 10500, 0, '4.7uF');
  Passive(Cp, '4.7 uF 16 V X7R 1206', 'SELECT', 'SELECT', 'Adjacent to U2 VIN; check input transients');
  Cp := Place('AP2112K-3.3TRG1', 'U2', 4600, 10900, 0, 'AP2112K-3.3TRG1');
  Active(Cp, 'TARGET', '1 VIN, 2 GND, 3 EN, 4 NC, 5 VOUT');
  At('U2', '1', 4400, 10800); At('U2', '3', 4400, 10600); At('U2', '5', 5600, 10800);
  At('U2', '4', 5600, 10600); At('U2', '2', 5000, 10200); At('C1', '1', 3600, 10800);
  W('4400,10800 4200,10800 3900,10800 3600,10800');
  W('4400,10600 4200,10600 4200,10800');
  W('3900,10800 3900,11000');
  Port(3900, 11000, 'VBUS_5V');
  StubPort('C1', '2', 100, 'GND');
  StubPort('U2', '2', 100, 'GND');
  PinNC('U2', '4');
  Cp := Place('C_0805', 'C2', 6200, 10500, 0, '2.2uF');
  Passive(Cp, '2.2 uF 10 V X7R 0805', 'SELECT', 'SELECT', 'Adjacent to U2 VOUT');
  Cp := Place('R_0603', 'R3', 6800, 10500, 0, '1k');
  Passive(Cp, '1 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'PWR LED series');
  Cp := Place('LTST-C190KGKT', 'D1', 6800, 9700, 0, 'PWR');
  Active(Cp, 'CANDIDATE', 'Green PWR LED. 1=K, 2=A. Check cathode marking');
  At('C2', '1', 6200, 10800); At('R3', '1', 6800, 10800); At('R3', '2', 6800, 10200);
  At('D1', '2', 6800, 10000); At('D1', '1', 6800, 9400);
  W('5600,10800 5900,10800 6200,10800 6800,10800');
  W('5900,10800 5900,11000');
  Port(5900, 11000, 'VDD_3V3');
  StubPort('C2', '2', 100, 'GND');
  W('6800,10200 6800,10000'); NetLbl(6800, 10100, 'PWR_A');
  StubPort('D1', '1', 100, 'GND');
  Txt(3800, 9700, 'EN = VIN (always on)');
end;

procedure McuSection;
var Cp : ISch_Component; Y : Integer;
begin
  Cp := Place('STM32F405RGT6', 'U1', 7600, 8800, 0, 'STM32F405RGT6');
  Active(Cp, 'TARGET', 'DS8626 Rev 12 Fig. 12 top view, pin 1 checked');
  At('U1', '1', 7400, 8700); At('U1', '12', 7400, 5000); At('U1', '14', 9600, 8700); At('U1', '36', 9600, 5600);
  { supply pins 1,19,32,48,64,13 -> one VDD_3V3 rail }
  for Y := 0 to 5 do W2(7400, 8700 - 100 * Y, 7200, 8700 - 100 * Y);
  W('7200,8200 7200,8300 7200,8400 7200,8500 7200,8600 7200,8700 7200,8900');
  Port(7200, 8900, 'VDD_3V3');
  StubLbl('U1', '31', 800, 'VCAP1');
  StubLbl('U1', '47', 800, 'VCAP2');
  StubLbl('U1', '7', 800, 'NRST');
  StubLbl('U1', '60', 800, 'BOOT0');
  StubLbl('U1', '28', 800, 'BOOT1');
  StubLbl('U1', '5', 800, 'HSE_IN');
  StubLbl('U1', '6', 800, 'HSE_OUT');
  { VSS 18, VSS 63, VSSA 12 -> GND }
  for Y := 0 to 2 do W2(7400, 5200 - 100 * Y, 7200, 5200 - 100 * Y);
  W('7200,5200 7200,5100 7200,5000 7200,4800');
  Port(7200, 4800, 'GND');
  { used GPIO }
  StubLbl('U1', '20', 900, 'SPI1_CS_N');
  StubLbl('U1', '21', 900, 'SPI1_SCK');
  StubLbl('U1', '22', 900, 'SPI1_MISO');
  StubLbl('U1', '23', 900, 'SPI1_MOSI');
  StubLbl('U1', '46', 900, 'SWDIO');
  StubLbl('U1', '49', 900, 'SWCLK');
  StubLbl('U1', '26', 900, 'STAT');
  StubLbl('U1', '58', 900, 'I2C1_SCL');
  StubLbl('U1', '59', 900, 'I2C1_SDA');
  { unused pins: explicit No-ERC markers }
  PinNC('U1', '2');  PinNC('U1', '3');  PinNC('U1', '4');  PinNC('U1', '8');  PinNC('U1', '9');
  PinNC('U1', '10'); PinNC('U1', '11'); PinNC('U1', '14'); PinNC('U1', '15'); PinNC('U1', '16');
  PinNC('U1', '17'); PinNC('U1', '24'); PinNC('U1', '25'); PinNC('U1', '27'); PinNC('U1', '29');
  PinNC('U1', '30'); PinNC('U1', '33'); PinNC('U1', '34'); PinNC('U1', '35'); PinNC('U1', '36');
  PinNC('U1', '37'); PinNC('U1', '38'); PinNC('U1', '39'); PinNC('U1', '40'); PinNC('U1', '41');
  PinNC('U1', '42'); PinNC('U1', '43'); PinNC('U1', '44'); PinNC('U1', '45'); PinNC('U1', '50');
  PinNC('U1', '51'); PinNC('U1', '52'); PinNC('U1', '53'); PinNC('U1', '54'); PinNC('U1', '55');
  PinNC('U1', '56'); PinNC('U1', '57'); PinNC('U1', '61'); PinNC('U1', '62');
  Txt(8200, 4500, 'Unused GPIO: No-ERC, left open');
  Txt(8200, 4350, '(set to analog mode in firmware)');
end;

procedure ResetSection;
var Cp : ISch_Component;
begin
  Txt(900, 9050, 'RESET / BOOT STRAPS / VCAP');
  W('1000,8600 1600,8600 2200,8600'); NetLbl(1050, 8600, 'NRST');
  Cp := Place('B3U-1000P', 'SW1', 1600, 8300, 0, 'RST');
  Active(Cp, 'CANDIDATE', 'N.O. momentary, top actuated, no ground terminal');
  Cp := Place('C_0603', 'C4', 2200, 8300, 0, '100nF');
  Passive(Cp, '100 nF 16 V X7R 0603', 'SELECT', 'SELECT', 'Near U1.7 NRST');
  At('SW1', '1', 1600, 8600); At('C4', '1', 2200, 8600);
  StubPort('SW1', '2', 100, 'GND');
  StubPort('C4', '2', 100, 'GND');
  Cp := Place('R_0603', 'R5', 3000, 8300, 0, '10k');
  Passive(Cp, '10 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'BOOT0 pull-down: boot main flash');
  StubLbl('R5', '1', 200, 'BOOT0');
  StubPort('R5', '2', 100, 'GND');
  Cp := Place('R_0603', 'R8', 3800, 8300, 0, '10k');
  Passive(Cp, '10 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'PB2/BOOT1 strap pull-down');
  StubLbl('R8', '1', 200, 'BOOT1');
  StubPort('R8', '2', 100, 'GND');
  Cp := Place('C_0805', 'C12', 4600, 8300, 0, '2.2uF');
  Passive(Cp, '2.2 uF 10 V X7R 0805, ESR < 2 ohm', 'SELECT', 'SELECT', 'VCAP_1 (U1.31) only; verify C at DC bias');
  StubLbl('C12', '1', 200, 'VCAP1');
  StubPort('C12', '2', 100, 'GND');
  Cp := Place('C_0805', 'C13', 5400, 8300, 0, '2.2uF');
  Passive(Cp, '2.2 uF 10 V X7R 0805, ESR < 2 ohm', 'SELECT', 'SELECT', 'VCAP_2 (U1.47) only; verify C at DC bias');
  StubLbl('C13', '1', 200, 'VCAP2');
  StubPort('C13', '2', 100, 'GND');
end;

procedure ClockSection;
var Cp : ISch_Component;
begin
  Txt(3300, 7050, 'HSE 8 MHz: C5/C6 10 pF C0G provisional (TUNE), R10 0R series link (TUNE)');
  Cp := Place('ABM3B-8.000MHZ-10-1-U-T', 'Y1', 4300, 6600, 0, '8MHz');
  Active(Cp, 'CANDIDATE', 'CL 10 pF; validate ESR, drive, C0');
  Cp.Designator.Location := Point(PX(4050), PY(6830));
  Cp.Comment.Location := Point(PX(4250), PY(6830));
  Cp := Place('C_0603', 'C5', 3600, 6300, 0, '10pF');
  Passive(Cp, '10 pF C0G +/-0.5 pF 0603', 'SELECT', 'TUNE', 'Provisional load at Y1.1');
  Cp := Place('C_0603', 'C6', 5000, 6300, 0, '10pF');
  Passive(Cp, '10 pF C0G +/-0.5 pF 0603', 'SELECT', 'TUNE', 'Provisional load at Y1.3');
  Cp := Place('R_0603', 'R10', 5600, 6600, 270, '0R');
  Passive(Cp, '0 Ohm 0603', 'SELECT', 'TUNE', 'HSE_OUT series tuning link');
  At('Y1', '1', 4000, 6600); At('Y1', '3', 4600, 6600); At('Y1', '2', 4200, 6300); At('Y1', '4', 4400, 6300);
  At('C5', '1', 3600, 6600); At('C6', '1', 5000, 6600); At('R10', '2', 5300, 6600); At('R10', '1', 5900, 6600);
  W('4000,6600 3600,6600'); NetLbl(3650, 6600, 'HSE_IN');
  W('4600,6600 5000,6600 5300,6600'); NetLbl(4650, 6600, 'XTAL_OUT');
  W('5900,6600 6300,6600'); NetLbl(5950, 6600, 'HSE_OUT');
  W('4200,6300 4200,6100 4300,6100 4400,6100 4400,6300');
  Port(4300, 6100, 'GND');
  StubPort('C5', '2', 100, 'GND');
  StubPort('C6', '2', 100, 'GND');
end;

procedure Cap(Des, Lr, Cmt, Val, Note, Tag : String; X : Integer);
var Cp : ISch_Component;
begin
  Cp := Place(Lr, Des, X, 5100, 0, Cmt);
  Passive(Cp, Val, 'SELECT', 'SELECT', Note);
  At(Des, '1', X, 5400); At(Des, '2', X, 4800);
  Txt(X - 150, 4550, Tag);
end;

procedure DecouplingSection;
begin
  Txt(1100, 5750, 'DECOUPLING: one cap per pin, place at the pin');
  Cap('C11', 'C_0603', '100nF', '100 nF 16 V X7R 0603', 'U1.1 VBAT dedicated', 'VBAT1', 1200);
  Cap('C7', 'C_0603', '100nF', '100 nF 16 V X7R 0603', 'U1.19 dedicated bypass', 'VDD19', 1800);
  Cap('C8', 'C_0603', '100nF', '100 nF 16 V X7R 0603', 'U1.32 dedicated bypass', 'VDD32', 2400);
  Cap('C9', 'C_0603', '100nF', '100 nF 16 V X7R 0603', 'U1.48 dedicated bypass', 'VDD48', 3000);
  Cap('C10', 'C_0603', '100nF', '100 nF 16 V X7R 0603', 'U1.64 dedicated bypass', 'VDD64', 3600);
  Cap('C3', 'C_1206', '10uF', '10 uF 10 V X7R 1206', 'U1 bulk; verify >= 4.7 uF effective', 'BULK', 4200);
  Cap('C14', 'C_0603', '100nF', '100 nF 16 V X7R 0603', 'U1.13 VDDA', 'VDDA13', 4800);
  Cap('C15', 'C_0805', '1uF', '1 uF 10 V X7R 0805', 'U1.13 VDDA', 'VDDA13', 5400);
  W('800,5400 1200,5400 1800,5400 2400,5400 3000,5400 3600,5400 4200,5400 4800,5400 5400,5400');
  W('800,5400 800,5600');
  Port(800, 5600, 'VDD_3V3');
  W('800,4800 1200,4800 1800,4800 2400,4800 3000,4800 3600,4800 4200,4800 4800,4800 5400,4800');
  W('800,4800 800,4600');
  Port(800, 4600, 'GND');
end;

procedure TestPointSection;
var Cp : ISch_Component;
begin
  Txt(900, 4150, 'TEST POINTS (top pads, no paste)');
  Cp := Place('TestPoint', 'TP1', 1200, 3600, 0, '5V');
  Active(Cp, 'PCB ONLY', 'Probe pad');
  Cp := Place('TestPoint', 'TP2', 2000, 3600, 0, '3V3');
  Active(Cp, 'PCB ONLY', 'Probe pad');
  Cp := Place('TestPoint', 'TP3', 2800, 3800, 180, 'GND');
  Active(Cp, 'PCB ONLY', 'Probe pad');
  Cp.Designator.Location := Point(PX(2900), PY(3950));
  Cp.Comment.Location := Point(PX(2900), PY(3820));
  Cp := Place('TestPoint', 'TP4', 3600, 3600, 0, 'NRST');
  Active(Cp, 'PCB ONLY', 'Probe pad');
  At('TP1', '1', 1200, 3600); At('TP3', '1', 2800, 3800);
  StubPort('TP1', '1', 200, 'VBUS_5V');
  StubPort('TP2', '1', 200, 'VDD_3V3');
  StubPort('TP3', '1', 200, 'GND');
  StubLbl('TP4', '1', 200, 'NRST');
end;

procedure HeaderSection;
var Cp : ISch_Component;
begin
  { J2 SWD }
  Cp := Place('HDR_SWD_1x05', 'J2', 13200, 9200, 0, 'SWD');
  Active(Cp, 'CANDIDATE', 'Wurth WR-PHD 61300511121, pin 1 at top. VTREF = 3V3 reference sense only');
  At('J2', '1', 13000, 9100); At('J2', '5', 13000, 8700);
  StubLbl('J2', '1', 800, 'SWDIO');
  StubLbl('J2', '2', 800, 'SWCLK');
  StubLbl('J2', '3', 800, 'NRST');
  StubLbl('J2', '4', 800, 'VDD_3V3');
  W('13000,8700 12800,8700 12800,8500'); Port(12800, 8500, 'GND');
  Txt(14100, 9000, 'SWD (custom 1x5)');
  Txt(14100, 8850, 'VTREF: 3V3 sense only');
  { J3 SPI1 }
  Cp := Place('HDR_SPI_1x06', 'J3', 13200, 7900, 0, 'SPI1');
  Active(Cp, 'CANDIDATE', 'Wurth WR-PHD 61300611121, pin 1 at top. 3V3 out only');
  At('J3', '1', 13000, 7800); At('J3', '6', 13000, 7300);
  StubLbl('J3', '1', 800, 'SPI1_CS_N');
  StubLbl('J3', '2', 800, 'SPI1_SCK');
  StubLbl('J3', '3', 800, 'SPI1_MISO');
  StubLbl('J3', '4', 800, 'SPI1_MOSI');
  StubLbl('J3', '5', 800, 'VDD_3V3');
  W('13000,7300 12800,7300 12800,7100'); Port(12800, 7100, 'GND');
  Txt(14100, 7700, 'SPI1 (AF5), 3V3 out');
  Cp := Place('R_0603', 'R9', 11200, 8200, 0, '10k');
  Passive(Cp, '10 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'Holds CS_N inactive (high) during reset');
  StubPort('R9', '1', 200, 'VDD_3V3');
  StubLbl('R9', '2', 200, 'SPI1_CS_N');
  { J4 I2C1 }
  Cp := Place('HDR_I2C_1x04', 'J4', 13200, 6600, 0, 'I2C1');
  Active(Cp, 'CANDIDATE', 'Wurth WR-PHD 61300411121, pin 1 at top. 3V3 out only');
  At('J4', '1', 13000, 6500); At('J4', '4', 13000, 6200);
  StubLbl('J4', '1', 800, 'I2C1_SCL');
  StubLbl('J4', '2', 800, 'I2C1_SDA');
  StubLbl('J4', '3', 800, 'VDD_3V3');
  W('13000,6200 12800,6200 12800,6000'); Port(12800, 6000, 'GND');
  Txt(14100, 6400, 'I2C1 (AF4 OD), 3V3 out');
  Cp := Place('R_0603', 'R6', 11000, 6400, 0, '4.7k');
  Passive(Cp, '4.7 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'SCL pull-up; check total bus pull-ups');
  Cp := Place('R_0603', 'R7', 11800, 6400, 0, '4.7k');
  Passive(Cp, '4.7 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'SDA pull-up; check total bus pull-ups');
  StubPort('R6', '1', 200, 'VDD_3V3');
  StubLbl('R6', '2', 200, 'I2C1_SCL');
  StubPort('R7', '1', 200, 'VDD_3V3');
  StubLbl('R7', '2', 200, 'I2C1_SDA');
  { STAT LED }
  Txt(11450, 4400, 'STAT LED: PB0 high = on');
  Cp := Place('R_0603', 'R4', 11000, 5000, 0, '1k');
  Passive(Cp, '1 kOhm 1% >=0.1 W', 'SELECT', 'SELECT', 'STAT LED series');
  Cp := Place('LTST-C190KGKT', 'D2', 11000, 4200, 0, 'STAT');
  Active(Cp, 'CANDIDATE', 'Green STAT LED. 1=K, 2=A. Check cathode marking');
  At('R4', '2', 11000, 4700); At('D2', '2', 11000, 4500);
  StubLbl('R4', '1', 200, 'STAT');
  W('11000,4700 11000,4500'); NetLbl(11000, 4600, 'STAT_A');
  StubPort('D2', '1', 100, 'GND');
end;

procedure NotesSection;
begin
  Txt(4500, 4000, 'NOTES');
  Txt(4500, 3850, '1. USB-C is a 5 V power input only (VBUS, CC1, CC2, GND, shell). Rev A baseline has no TVS or fuse; see STATUS.md.');
  Txt(4500, 3700, '2. U2 AP2112K-3.3: C1 4.7 uF at VIN, C2 2.2 uF at VOUT, EN tied to VIN. VBUS max 5.5 V into a 6.5 V abs-max part.');
  Txt(4500, 3550, '3. VCAP_1 / VCAP_2 each go only to their own 2.2 uF (C12, C13), ESR < 2 ohm (DS8626 Table 16).');
  Txt(4500, 3400, '4. BOOT0 (pin 60) and PB2/BOOT1 (pin 28) have 10k pull-downs: boot from main flash.');
  Txt(4500, 3250, '5. NRST: SW1 to GND, C4 100 nF, J2.3 (SWD reset) and TP4; internal pull-up 30-50 kohm.');
  Txt(4500, 3100, '6. HSE: CL 10 pF crystal; C5 = C6 = 10 pF assumes about 5 pF stray. Tune on the prototype.');
  Txt(4500, 2950, '7. Pin numbers per ST DS8626 Rev 12 Figure 12. Footprints from manufacturer drawings (see STATUS.md).');
  Txt(4500, 2800, '8. Passive MPNs are SELECT items: value, size and rating are in each part''s parameters.');
end;

procedure BuildSch;
var Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  Refs := TStringList.Create;
  Comps := TInterfaceList.Create;
  Errs := 0;
  L('start ' + DateTimeToStr(Now));
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  Sch := SchServer.GetCurrentSchDocument;
  if Sch = nil then begin L('no schematic'); exit; end;
  L('sheet ' + Sch.DocumentName);
  ClearSheet;
  Sch.SheetStyle := eSheetA3;
  PowerSection;   L('power done errs=' + IntToStr(Errs));
  McuSection;     L('mcu done errs=' + IntToStr(Errs));
  ResetSection;   L('reset done errs=' + IntToStr(Errs));
  ClockSection;   L('clock done errs=' + IntToStr(Errs));
  DecouplingSection; L('decoupling done errs=' + IntToStr(Errs));
  TestPointSection;  L('tp done errs=' + IntToStr(Errs));
  HeaderSection;     L('headers done errs=' + IntToStr(Errs));
  NotesSection;
  L('components placed=' + IntToStr(Refs.Count));
  Sch.GraphicallyInvalidate;
  Doc.Modified := True;
  L('save=' + BoolToStr(Doc.DoFileSave(''), True));
  L('done errs=' + IntToStr(Errs));
end;
