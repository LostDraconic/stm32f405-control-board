{ Builds STM32F405_RevA.SchLib: one symbol per kit part family, each with a footprint
  link to STM32F405_RevA.PcbLib. Units are mils. A pin's electrical hot spot is at
  Location + PinLength in the pin's orientation direction (verified in TestSch.pas). }
var
  LogSL : TStringList;
  Lib   : ISch_Lib;
  Cmp   : ISch_Component;

const
  LOGF   = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_schlib.txt';
  SCHLIB = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchLib';
  PCBLIBNAME = 'STM32F405_RevA.PcbLib';

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

function M(V : Integer) : Integer;
begin
  Result := MilsToCoord(V);
end;

procedure NewSym(LibRef, Desc, Prefix, CommentTxt : String; DX, DY, CX, CY : Integer);
begin
  Cmp := SchServer.SchObjectFactory(eSchComponent, eCreate_Default);
  Cmp.CurrentPartID := 1;
  Cmp.DisplayMode := 0;
  Cmp.LibReference := LibRef;
  Cmp.ComponentDescription := Desc;
  Cmp.Designator.Text := Prefix + '?';
  Cmp.Designator.Location := Point(M(DX), M(DY));
  Cmp.Comment.Text := CommentTxt;
  Cmp.Comment.Location := Point(M(CX), M(CY));
  L('symbol ' + LibRef);
end;

procedure AddPin(Des, Nm : String; X, Y, Len : Integer; Orient : TRotationBy90; Elec : TPinElectrical; ShowNm, ShowDes : Boolean);
var P : ISch_Pin;
begin
  P := SchServer.SchObjectFactory(ePin, eCreate_Default);
  P.Location := Point(M(X), M(Y));
  P.Orientation := Orient;
  P.PinLength := M(Len);
  P.Designator := Des;
  P.Name := Nm;
  P.Electrical := Elec;
  P.ShowName := ShowNm;
  P.ShowDesignator := ShowDes;
  P.OwnerPartId := 1;
  P.OwnerPartDisplayMode := 0;
  Cmp.AddSchObject(P);
end;

procedure Body(X1, Y1, X2, Y2 : Integer; Solid : Boolean);
var R : ISch_Rectangle;
begin
  R := SchServer.SchObjectFactory(eRectangle, eCreate_Default);
  R.Location := Point(M(X1), M(Y1));
  R.Corner := Point(M(X2), M(Y2));
  R.LineWidth := eSmall;
  R.IsSolid := Solid;
  R.OwnerPartId := 1;
  R.OwnerPartDisplayMode := 0;
  Cmp.AddSchObject(R);
end;

procedure Seg(X1, Y1, X2, Y2 : Integer);
var Q : ISch_Line;
begin
  Q := SchServer.SchObjectFactory(eLine, eCreate_Default);
  Q.Location := Point(M(X1), M(Y1));
  Q.Corner := Point(M(X2), M(Y2));
  Q.LineWidth := eSmall;
  Q.OwnerPartId := 1;
  Q.OwnerPartDisplayMode := 0;
  Cmp.AddSchObject(Q);
end;

procedure Ring(X, Y, R : Integer);
var A : ISch_Arc;
begin
  A := SchServer.SchObjectFactory(eArc, eCreate_Default);
  A.Location := Point(M(X), M(Y));
  A.Radius := M(R);
  A.StartAngle := 0;
  A.EndAngle := 360;
  A.LineWidth := eSmall;
  A.OwnerPartId := 1;
  A.OwnerPartDisplayMode := 0;
  Cmp.AddSchObject(A);
end;

procedure Prm(Nm, Val : String);
var P : ISch_Parameter;
begin
  P := SchServer.SchObjectFactory(eParameter, eCreate_Default);
  P.Name := Nm;
  P.Text := Val;
  P.IsHidden := True;
  P.Location := Point(0, 0);
  P.OwnerPartId := 1;
  P.OwnerPartDisplayMode := 0;
  Cmp.AddSchObject(P);
end;

procedure Footprint(ModelName : String);
var Impl : ISch_Implementation;
begin
  Impl := Cmp.AddSchImplementation;
  Impl.ClearAllDatafileLinks;
  Impl.Description := 'Footprint from ' + PCBLIBNAME;
  Impl.ModelName := ModelName;
  Impl.ModelType := 'PCBLIB';
  Impl.AddDataFileLink(ModelName, PCBLIBNAME, 'PCBLIB');
  Impl.IsCurrent := True;
end;

procedure Commit;
begin
  Lib.AddSchComponent(Cmp);
  SchServer.RobotManager.SendMessage(nil, c_BroadCast, SCHM_PrimitiveRegistration, Cmp.I_ObjectAddress);
end;

{ ---------------- symbols ---------------- }

procedure LeftPin(K : Integer; Des, Nm : String; Elec : TPinElectrical);
begin
  AddPin(Des, Nm, 0, -100 * K, 200, eRotate180, Elec, True, True);
end;

procedure RightPin(K : Integer; Des, Nm : String; Elec : TPinElectrical);
begin
  AddPin(Des, Nm, 1800, -100 * K, 200, eRotate0, Elec, True, True);
end;

procedure SymU1;
begin
  NewSym('STM32F405RGT6', 'ST STM32F405RGT6, Arm Cortex-M4F MCU, 1 MB flash, LQFP64 10x10 mm. Pin numbers per DS8626 Rev 12 Figure 12.', 'U', 'STM32F405RGT6', 0, 60, 0, -4060);
  Body(0, 0, 1800, -3900, True);
  LeftPin(1, '1', 'VBAT', eElectricPower);
  LeftPin(2, '19', 'VDD', eElectricPower);
  LeftPin(3, '32', 'VDD', eElectricPower);
  LeftPin(4, '48', 'VDD', eElectricPower);
  LeftPin(5, '64', 'VDD', eElectricPower);
  LeftPin(6, '13', 'VDDA', eElectricPower);
  LeftPin(8, '31', 'VCAP_1', eElectricPower);
  LeftPin(9, '47', 'VCAP_2', eElectricPower);
  LeftPin(11, '7', 'NRST', eElectricIO);
  LeftPin(12, '60', 'BOOT0', eElectricInput);
  LeftPin(13, '28', 'PB2-BOOT1', eElectricIO);
  LeftPin(15, '5', 'PH0-OSC_IN', eElectricIO);
  LeftPin(16, '6', 'PH1-OSC_OUT', eElectricIO);
  LeftPin(18, '8', 'PC0', eElectricIO);
  LeftPin(19, '9', 'PC1', eElectricIO);
  LeftPin(20, '10', 'PC2', eElectricIO);
  LeftPin(21, '11', 'PC3', eElectricIO);
  LeftPin(22, '24', 'PC4', eElectricIO);
  LeftPin(23, '25', 'PC5', eElectricIO);
  LeftPin(24, '37', 'PC6', eElectricIO);
  LeftPin(25, '38', 'PC7', eElectricIO);
  LeftPin(26, '39', 'PC8', eElectricIO);
  LeftPin(27, '40', 'PC9', eElectricIO);
  LeftPin(28, '51', 'PC10', eElectricIO);
  LeftPin(29, '52', 'PC11', eElectricIO);
  LeftPin(30, '53', 'PC12', eElectricIO);
  LeftPin(31, '2', 'PC13', eElectricIO);
  LeftPin(32, '3', 'PC14-OSC32_IN', eElectricIO);
  LeftPin(33, '4', 'PC15-OSC32_OUT', eElectricIO);
  LeftPin(34, '54', 'PD2', eElectricIO);
  LeftPin(36, '18', 'VSS', eElectricPower);
  LeftPin(37, '63', 'VSS', eElectricPower);
  LeftPin(38, '12', 'VSSA', eElectricPower);
  RightPin(1, '14', 'PA0-WKUP', eElectricIO);
  RightPin(2, '15', 'PA1', eElectricIO);
  RightPin(3, '16', 'PA2', eElectricIO);
  RightPin(4, '17', 'PA3', eElectricIO);
  RightPin(5, '20', 'PA4', eElectricIO);
  RightPin(6, '21', 'PA5', eElectricIO);
  RightPin(7, '22', 'PA6', eElectricIO);
  RightPin(8, '23', 'PA7', eElectricIO);
  RightPin(9, '41', 'PA8', eElectricIO);
  RightPin(10, '42', 'PA9', eElectricIO);
  RightPin(11, '43', 'PA10', eElectricIO);
  RightPin(12, '44', 'PA11', eElectricIO);
  RightPin(13, '45', 'PA12', eElectricIO);
  RightPin(14, '46', 'PA13-SWDIO', eElectricIO);
  RightPin(15, '49', 'PA14-SWCLK', eElectricIO);
  RightPin(16, '50', 'PA15', eElectricIO);
  RightPin(18, '26', 'PB0', eElectricIO);
  RightPin(19, '27', 'PB1', eElectricIO);
  RightPin(20, '55', 'PB3', eElectricIO);
  RightPin(21, '56', 'PB4', eElectricIO);
  RightPin(22, '57', 'PB5', eElectricIO);
  RightPin(23, '58', 'PB6', eElectricIO);
  RightPin(24, '59', 'PB7', eElectricIO);
  RightPin(25, '61', 'PB8', eElectricIO);
  RightPin(26, '62', 'PB9', eElectricIO);
  RightPin(27, '29', 'PB10', eElectricIO);
  RightPin(28, '30', 'PB11', eElectricIO);
  RightPin(29, '33', 'PB12', eElectricIO);
  RightPin(30, '34', 'PB13', eElectricIO);
  RightPin(31, '35', 'PB14', eElectricIO);
  RightPin(32, '36', 'PB15', eElectricIO);
  Prm('Manufacturer', 'STMicroelectronics');
  Prm('Manufacturer Part Number', 'STM32F405RGT6');
  Prm('Datasheet', 'DS8626 Rev 12');
  Footprint('LQFP64_10x10mm_P0.5mm');
  Commit;
end;

procedure SymU2;
begin
  NewSym('AP2112K-3.3TRG1', 'Diodes AP2112K-3.3, 600 mA CMOS LDO, 3.3 V fixed, SOT25. 1 VIN, 2 GND, 3 EN, 4 NC, 5 VOUT.', 'U', 'AP2112K-3.3TRG1', 0, 60, 0, -660);
  Body(0, 0, 800, -500, True);
  AddPin('1', 'VIN', 0, -100, 200, eRotate180, eElectricPower, True, True);
  AddPin('3', 'EN', 0, -300, 200, eRotate180, eElectricInput, True, True);
  AddPin('5', 'VOUT', 800, -100, 200, eRotate0, eElectricPower, True, True);
  AddPin('4', 'NC', 800, -300, 200, eRotate0, eElectricPassive, True, True);
  AddPin('2', 'GND', 400, -500, 200, eRotate270, eElectricPower, True, True);
  Prm('Manufacturer', 'Diodes Incorporated');
  Prm('Manufacturer Part Number', 'AP2112K-3.3TRG1');
  Prm('Datasheet', 'AP2112 DS33133');
  Footprint('SOT25_Diodes');
  Commit;
end;

procedure SymJ1;
begin
  NewSym('USB4125-GF-A-0190', 'GCT USB4125 USB Type-C receptacle, power only (VBUS, CC1, CC2, GND), 4 shell stakes SH1-SH4 (local IDs).', 'J', 'USB-C PWR', 0, 60, 0, -1160);
  Body(0, 0, 1000, -800, True);
  AddPin('A9', 'VBUS', 1000, -100, 200, eRotate0, eElectricPassive, True, True);
  AddPin('B9', 'VBUS', 1000, -200, 200, eRotate0, eElectricPassive, True, True);
  AddPin('A5', 'CC1', 1000, -300, 200, eRotate0, eElectricPassive, True, True);
  AddPin('B5', 'CC2', 1000, -400, 200, eRotate0, eElectricPassive, True, True);
  AddPin('A12', 'GND', 1000, -500, 200, eRotate0, eElectricPassive, True, True);
  AddPin('B12', 'GND', 1000, -600, 200, eRotate0, eElectricPassive, True, True);
  AddPin('SH1', 'SH', 200, -800, 200, eRotate270, eElectricPassive, False, True);
  AddPin('SH2', 'SH', 400, -800, 200, eRotate270, eElectricPassive, False, True);
  AddPin('SH3', 'SH', 600, -800, 200, eRotate270, eElectricPassive, False, True);
  AddPin('SH4', 'SH', 800, -800, 200, eRotate270, eElectricPassive, False, True);
  Prm('Manufacturer', 'GCT');
  Prm('Manufacturer Part Number', 'USB4125-GF-A-0190');
  Prm('Datasheet', 'USB4125 drawing Rev A6');
  Footprint('GCT_USB4125-GF-A-0190');
  Commit;
end;

procedure SymHeader(LibRef, Desc, Mpn, Fp : String; N : Integer; N1, N2, N3, N4, N5, N6 : String);
var I : Integer; Nm : String;
begin
  NewSym(LibRef, Desc, 'J', LibRef, 0, 60, 0, -100 * (N + 1) - 160);
  Body(0, 0, 700, -100 * (N + 1), True);
  for I := 1 to N do
  begin
    case I of
      1 : Nm := N1;
      2 : Nm := N2;
      3 : Nm := N3;
      4 : Nm := N4;
      5 : Nm := N5;
    else
      Nm := N6;
    end;
    AddPin(IntToStr(I), Nm, 0, -100 * I, 200, eRotate180, eElectricPassive, True, True);
  end;
  Prm('Manufacturer', 'Wurth Elektronik');
  Prm('Manufacturer Part Number', Mpn);
  Footprint(Fp);
  Commit;
end;

procedure SymY1;
begin
  NewSym('ABM3B-8.000MHZ-10-1-U-T', 'Abracon ABM3B 8.000 MHz crystal, CL 10 pF, +/-10 ppm, 5.0x3.2 mm. Pins 1 and 3 crystal, 2 and 4 case.', 'Y', '8 MHz CL10pF', -300, 230, -300, -470);
  Body(-150, -200, 150, 170, False);
  Body(-40, -100, 40, 100, False);
  Seg(-80, -100, -80, 100);
  Seg(80, -100, 80, 100);
  Seg(-150, 0, -80, 0);
  Seg(80, 0, 150, 0);
  AddPin('1', 'X1', -150, 0, 150, eRotate180, eElectricPassive, False, True);
  AddPin('3', 'X2', 150, 0, 150, eRotate0, eElectricPassive, False, True);
  AddPin('2', 'CASE', -100, -200, 100, eRotate270, eElectricPassive, False, True);
  AddPin('4', 'CASE', 100, -200, 100, eRotate270, eElectricPassive, False, True);
  Prm('Manufacturer', 'Abracon');
  Prm('Manufacturer Part Number', 'ABM3B-8.000MHZ-10-1-U-T');
  Footprint('XTAL_Abracon_ABM3B_5.0x3.2mm');
  Commit;
end;

procedure SymSW;
begin
  NewSym('B3U-1000P', 'Omron B3U-1000P tactile switch, normally open, top actuated, 2 terminals.', 'SW', 'B3U-1000P', 150, 50, 150, -60);
  Seg(0, -100, -90, 80);
  Seg(-140, 40, -60, 40);
  Seg(-100, 40, -100, 120);
  AddPin('1', '1', 0, 100, 200, eRotate90, eElectricPassive, False, False);
  AddPin('2', '2', 0, -100, 200, eRotate270, eElectricPassive, False, False);
  Prm('Manufacturer', 'Omron');
  Prm('Manufacturer Part Number', 'B3U-1000P');
  Footprint('SW_Omron_B3U-1000P');
  Commit;
end;

procedure SymLED;
begin
  NewSym('LTST-C190KGKT', 'Lite-On LTST-C190KGKT green LED 0603. Pin 1 = cathode (K), pin 2 = anode (A).', 'D', 'Green', 150, 50, 150, -60);
  Seg(-80, 60, 80, 60);
  Seg(80, 60, 0, -60);
  Seg(0, -60, -80, 60);
  Seg(-80, -60, 80, -60);
  Seg(100, 10, 170, 80);
  Seg(100, -40, 170, 30);
  AddPin('2', 'A', 0, 60, 240, eRotate90, eElectricPassive, False, False);
  AddPin('1', 'K', 0, -60, 240, eRotate270, eElectricPassive, False, False);
  Prm('Manufacturer', 'Lite-On');
  Prm('Manufacturer Part Number', 'LTST-C190KGKT');
  Footprint('LED_0603_LiteOn_LTST-C190');
  Commit;
end;

procedure SymR;
begin
  NewSym('R_0603', 'Chip resistor, 0603 (1608 metric).', 'R', 'R', 100, 30, 100, -80);
  Body(-40, -100, 40, 100, False);
  AddPin('1', '1', 0, 100, 200, eRotate90, eElectricPassive, False, False);
  AddPin('2', '2', 0, -100, 200, eRotate270, eElectricPassive, False, False);
  Footprint('R_0603_1608Metric');
  Commit;
end;

procedure SymC(LibRef, Desc, Fp : String);
begin
  NewSym(LibRef, Desc, 'C', 'C', 150, 30, 150, -80);
  Seg(-100, 30, 100, 30);
  Seg(-100, -30, 100, -30);
  AddPin('1', '1', 0, 30, 270, eRotate90, eElectricPassive, False, False);
  AddPin('2', '2', 0, -30, 270, eRotate270, eElectricPassive, False, False);
  Footprint(Fp);
  Commit;
end;

procedure SymTP;
begin
  NewSym('TestPoint', 'Test point: top exposed copper pad, D1.5 mm, no paste.', 'TP', 'TP', 100, -250, 100, -350);
  Ring(0, -200, 50);
  AddPin('1', '1', 0, -150, 150, eRotate90, eElectricPassive, False, False);
  Footprint('TestPoint_Pad_D1.5mm');
  Commit;
end;

{ ---------------- readback ---------------- }

procedure DumpSchLib(FName : String);
var SL : TStringList; It, PI : ISch_Iterator; C : ISch_Component; O : ISch_GraphicalObject; P : ISch_Pin;
    Impl : ISch_Implementation; NP : Integer; S : String;
begin
  SL := TStringList.Create;
  Lib := SchServer.GetCurrentSchDocument;
  SL.Add('SCHLIB ' + Lib.DocumentName + ' read ' + DateTimeToStr(Now));
  It := Lib.SchLibIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eSchComponent));
  C := It.FirstSchObject;
  while C <> nil do
  begin
    SL.Add('SYMBOL ' + C.LibReference + ' designator=' + C.Designator.Text + ' comment=' + C.Comment.Text);
    NP := 0;
    PI := C.SchIterator_Create;
    PI.AddFilter_ObjectSet(MkSet(ePin, eImplementation));
    O := PI.FirstSchObject;
    while O <> nil do
    begin
      if O.ObjectId = ePin then
      begin
        P := O;
        Inc(NP);
        SL.Add('  pin ' + P.Designator + ' name=' + P.Name + ' x=' + IntToStr(CoordToMils(P.Location.X)) + ' y=' + IntToStr(CoordToMils(P.Location.Y)) +
               ' orient=' + IntToStr(P.Orientation) + ' len=' + IntToStr(CoordToMils(P.PinLength)) + ' elec=' + IntToStr(P.Electrical));
      end
      else
      begin
        Impl := O;
        SL.Add('  model ' + Impl.ModelType + ' ' + Impl.ModelName + ' current=' + BoolToStr(Impl.IsCurrent, True) + ' links=' + IntToStr(Impl.DatafileLinkCount));
      end;
      O := PI.NextSchObject;
    end;
    C.SchIterator_Destroy(PI);
    SL.Add('  pins=' + IntToStr(NP));
    SL.SaveToFile(FName);
    C := It.NextSchObject;
  end;
  Lib.SchIterator_Destroy(It);
  SL.SaveToFile(FName);
end;

procedure BuildSchLib;
var Doc, OldDoc : IServerDocument; It : ISch_Iterator; C, Def : ISch_Component;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now));
  OldDoc := Client.GetDocumentByPath(SCHLIB);
  if OldDoc <> nil then
  begin
    OldDoc.Modified := False;
    Client.CloseDocument(OldDoc);
    L('closed existing SchLib editor');
  end;
  Doc := CreateNewFreeDocumentFromDocumentKind('SCHLIB');
  Doc.SetFileName(SCHLIB);
  Client.ShowDocument(Doc);
  Lib := SchServer.GetCurrentSchDocument;
  if Lib = nil then begin L('no current sch lib'); exit; end;
  Def := nil;
  It := Lib.SchLibIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eSchComponent));
  C := It.FirstSchObject;
  while C <> nil do begin L('default ' + C.LibReference); Def := C; C := It.NextSchObject; end;
  Lib.SchIterator_Destroy(It);

  SymU1;
  SymU2;
  SymJ1;
  SymHeader('HDR_SWD_1x05', 'SWD header 1x5 2.54 mm (custom pinout): 1 SWDIO, 2 SWCLK, 3 NRST, 4 VTREF 3V3 (reference sense only), 5 GND.', '61300511121', 'PinHeader_1x05_P2.54mm_Vertical', 5, 'SWDIO', 'SWCLK', 'NRST', 'VTREF_3V3', 'GND', '');
  SymHeader('HDR_SPI_1x06', 'SPI1 header 1x6 2.54 mm: 1 CS_N, 2 SCK, 3 MISO, 4 MOSI, 5 3V3 out, 6 GND.', '61300611121', 'PinHeader_1x06_P2.54mm_Vertical', 6, 'CS_N', 'SCK', 'MISO', 'MOSI', '3V3', 'GND');
  SymHeader('HDR_I2C_1x04', 'I2C1 header 1x4 2.54 mm: 1 SCL, 2 SDA, 3 3V3 out, 4 GND.', '61300411121', 'PinHeader_1x04_P2.54mm_Vertical', 4, 'SCL', 'SDA', '3V3', 'GND', '', '');
  SymY1;
  SymSW;
  SymLED;
  SymR;
  SymC('C_0603', 'Ceramic capacitor, 0603 (1608 metric).', 'C_0603_1608Metric');
  SymC('C_0805', 'Ceramic capacitor, 0805 (2012 metric).', 'C_0805_2012Metric');
  SymC('C_1206', 'Ceramic capacitor, 1206 (3216 metric).', 'C_1206_3216Metric');
  SymTP;

  if Def <> nil then
  begin
    Lib.RemoveSchComponent(Def);
    L('removed default ' + Def.LibReference);
  end;
  Lib.GraphicallyInvalidate;
  Doc.Modified := True;
  L('save=' + BoolToStr(Doc.DoFileSave(''), True));
  L('done');
end;

procedure ReopenSchLib;
var Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Doc := Client.GetDocumentByPath(SCHLIB);
  if Doc <> nil then begin Client.CloseDocument(Doc); L('closed for reopen'); end;
  Doc := Client.OpenDocument('SCHLIB', SCHLIB);
  Client.ShowDocument(Doc);
  DumpSchLib('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\readback_schlib.txt');
  L('reopen dump done');
end;
