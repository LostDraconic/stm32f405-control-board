{ Builds STM32F405_RevA.PcbLib footprints from manufacturer drawing values (mm).
  Sources are listed per footprint in the Description field and in STATUS.md. }
var
  LogSL : TStringList;
  Lib   : IPCB_Library;
  Fp    : IPCB_LibComponent;
  XO, YO : TCoord;

const
  LOGF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_pcblib.txt';
  LIBPATH = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbLib';
  SW = 0.15;   { silkscreen line width }
  CW = 0.05;   { courtyard / assembly line width }

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

function MM(V : Double) : TCoord;
begin
  Result := MMsToCoord(V);
end;

procedure Reg(O : IPCB_Primitive);
begin
  Fp.AddPCBObject(O);
  PCBServer.SendMessageToRobots(Fp.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, O.I_ObjectAddress);
end;

function CountGroup(Comp : IPCB_LibComponent) : Integer;
var GI : IPCB_GroupIterator; O : IPCB_Primitive;
begin
  Result := 0;
  GI := Comp.GroupIterator_Create;
  O := GI.FirstPCBObject;
  while O <> nil do begin Inc(Result); O := GI.NextPCBObject; end;
  Comp.GroupIterator_Destroy(GI);
end;

procedure NewFp(Name, Desc : String; H : Double);
begin
  Fp := PCBServer.CreatePCBLibComp;
  Fp.Name := Name;
  Fp.Description := Desc;
  Fp.Height := MM(H);
  Lib.RegisterComponent(Fp);
  { do not make Fp current here: primitives added with Fp.AddPCBObject while Fp is the
    current footprint are dropped when the editor switches footprints (verified by test) }
  PCBServer.PreProcess;
  L('footprint ' + Name);
end;

procedure EndFp;
begin
  PCBServer.PostProcess;
  L('  primitives=' + IntToStr(CountGroup(Fp)));
end;

procedure SmdPad(N : String; X, Y, W, H : Double; Rnd : Boolean);
var P : IPCB_Pad;
begin
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.Mode := ePadMode_Simple;
  P.X := XO + MM(X);
  P.Y := YO + MM(Y);
  P.TopXSize := MM(W);
  P.TopYSize := MM(H);
  if Rnd then P.TopShape := eRounded else P.TopShape := eRectangular;
  P.HoleSize := 0;
  P.Layer := eTopLayer;
  P.Name := N;
  Reg(P);
end;

procedure ThPad(N : String; X, Y, W, H, Hole : Double; Square : Boolean);
var P : IPCB_Pad;
begin
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.Mode := ePadMode_Simple;
  P.X := XO + MM(X);
  P.Y := YO + MM(Y);
  P.Layer := eMultiLayer;
  P.HoleSize := MM(Hole);
  P.Plated := True;
  P.TopXSize := MM(W); P.TopYSize := MM(H);
  P.MidXSize := MM(W); P.MidYSize := MM(H);
  P.BotXSize := MM(W); P.BotYSize := MM(H);
  if Square then
  begin
    P.TopShape := eRectangular; P.MidShape := eRectangular; P.BotShape := eRectangular;
  end
  else
  begin
    P.TopShape := eRounded; P.MidShape := eRounded; P.BotShape := eRounded;
  end;
  P.Name := N;
  Reg(P);
end;

{ plated slot: Wd = slot width (finished), Ln = slot length, along Y (rotation 90) }
procedure SlotPad(N : String; X, Y, PW, PH, Wd, SLen : Double);
var P : IPCB_Pad;
begin
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.Mode := ePadMode_Simple;
  P.X := XO + MM(X);
  P.Y := YO + MM(Y);
  P.Layer := eMultiLayer;
  P.Plated := True;
  P.TopXSize := MM(PW); P.TopYSize := MM(PH);
  P.MidXSize := MM(PW); P.MidYSize := MM(PH);
  P.BotXSize := MM(PW); P.BotYSize := MM(PH);
  P.TopShape := eRounded; P.MidShape := eRounded; P.BotShape := eRounded;
  P.HoleType := eSlotHole;
  P.HoleSize := MM(Wd);
  P.HoleWidth := MM(SLen);
  P.HoleRotation := 90;
  P.Name := N;
  Reg(P);
end;

procedure TpPad(N : String; D : Double);
var P : IPCB_Pad;
begin
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.Mode := ePadMode_Simple;
  P.X := XO; P.Y := YO;
  P.TopXSize := MM(D); P.TopYSize := MM(D);
  P.TopShape := eRounded;
  P.HoleSize := 0;
  P.Layer := eTopLayer;
  P.Name := N;
  { paste suppression is applied by a PCB paste-mask rule scoped to this footprint
    (setting the pad paste fields from script crashed ScriptingSystem.DLL) }
  Reg(P);
end;

procedure SLine(X1, Y1, X2, Y2, W : Double; Lay : TLayer);
var T : IPCB_Track;
begin
  T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
  T.X1 := XO + MM(X1); T.Y1 := YO + MM(Y1);
  T.X2 := XO + MM(X2); T.Y2 := YO + MM(Y2);
  T.Width := MM(W);
  T.Layer := Lay;
  Reg(T);
end;

procedure Box(X1, Y1, X2, Y2, W : Double; Lay : TLayer);
begin
  SLine(X1, Y1, X2, Y1, W, Lay);
  SLine(X2, Y1, X2, Y2, W, Lay);
  SLine(X2, Y2, X1, Y2, W, Lay);
  SLine(X1, Y2, X1, Y1, W, Lay);
end;

procedure Circ(X, Y, R, W : Double; Lay : TLayer);
var A : IPCB_Arc;
begin
  A := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);
  A.XCenter := XO + MM(X); A.YCenter := YO + MM(Y);
  A.Radius := MM(R);
  A.LineWidth := MM(W);
  A.StartAngle := 0; A.EndAngle := 360;
  A.Layer := Lay;
  Reg(A);
end;

procedure Courtyard(X1, Y1, X2, Y2 : Double);
begin
  Box(X1, Y1, X2, Y2, CW, eMechanical15);
end;

procedure Assy(X1, Y1, X2, Y2 : Double);
begin
  Box(X1, Y1, X2, Y2, CW, eMechanical13);
end;

{ ---------------- footprints ---------------- }

procedure MakeLQFP64;
var N : Integer; S : Double;
begin
  NewFp('LQFP64_10x10mm_P0.5mm', 'ST LQFP64 10x10 0.5 pitch. IPC-7351B nominal from DS8626 Rev12 Table 92: pads 1.50x0.30 at +/-5.70 (Z 12.9, G 9.9). Pin 1 top-left, CCW (Fig.12 top view).', 1.6);
  for N := 1 to 16 do SmdPad(IntToStr(N), -5.70, 3.75 - 0.5 * (N - 1), 1.50, 0.30, False);
  for N := 17 to 32 do SmdPad(IntToStr(N), -3.75 + 0.5 * (N - 17), -5.70, 0.30, 1.50, False);
  for N := 33 to 48 do SmdPad(IntToStr(N), 5.70, -3.75 + 0.5 * (N - 33), 1.50, 0.30, False);
  for N := 49 to 64 do SmdPad(IntToStr(N), 3.75 - 0.5 * (N - 49), 5.70, 0.30, 1.50, False);
  S := 5.15;
  { corner marks, pin-1 corner chamfered }
  SLine(S, 4.20, S, S, SW, eTopOverlay);   SLine(S, S, 4.20, S, SW, eTopOverlay);
  SLine(S, -4.20, S, -S, SW, eTopOverlay); SLine(S, -S, 4.20, -S, SW, eTopOverlay);
  SLine(-S, -4.20, -S, -S, SW, eTopOverlay); SLine(-S, -S, -4.20, -S, SW, eTopOverlay);
  SLine(-S, 4.20, -4.20, S, SW, eTopOverlay);
  Circ(-7.00, 3.75, 0.15, 0.20, eTopOverlay);
  Assy(-5.0, -5.0, 5.0, 5.0);
  SLine(-5.0, 4.0, -4.0, 5.0, CW, eMechanical13);
  Courtyard(-6.75, -6.75, 6.75, 6.75);
  EndFp;
end;

procedure MakeSOT25;
begin
  NewFp('SOT25_Diodes', 'Diodes SOT25 (DS39724 suggested pad X0.55 Y0.80 C1 2.40 C2 0.95; Y extended to 0.90 per +0.2 Z note). 1 VIN 2 GND 3 EN 4 NC 5 VOUT.', 1.3);
  SmdPad('1', -0.95, -1.25, 0.55, 0.90, False);
  SmdPad('2',  0.00, -1.25, 0.55, 0.90, False);
  SmdPad('3',  0.95, -1.25, 0.55, 0.90, False);
  SmdPad('4',  0.95,  1.25, 0.55, 0.90, False);
  SmdPad('5', -0.95,  1.25, 0.55, 0.90, False);
  SLine(-1.60, -0.55, -1.60, 0.55, SW, eTopOverlay);
  SLine( 1.60, -0.55,  1.60, 0.55, SW, eTopOverlay);
  Circ(-1.80, -1.25, 0.15, 0.20, eTopOverlay);
  Assy(-1.5, -0.8, 1.5, 0.8);
  Courtyard(-2.05, -1.95, 2.05, 1.95);
  EndFp;
end;

procedure MakeUSB4125;
begin
  NewFp('GCT_USB4125-GF-A-0190', 'GCT USB4125 power-only Type-C, drawing Rev A6. Origin = receptacle front face (board-edge datum) centre; +Y into board. SH1..SH4 = local shell-stake IDs (front L/R, rear L/R). 0190 = 1.90 mm stakes.', 3.16);
  SmdPad('B12', -2.75, 6.48, 0.80, 1.20, False);
  SmdPad('B9',  -1.52, 6.48, 0.76, 1.20, False);
  SmdPad('A5',  -0.50, 6.48, 0.70, 1.20, False);
  SmdPad('B5',   0.50, 6.48, 0.70, 1.20, False);
  SmdPad('A9',   1.52, 6.48, 0.76, 1.20, False);
  SmdPad('A12',  2.75, 6.48, 0.80, 1.20, False);
  SlotPad('SH1', -4.32, 2.60, 1.10, 1.70, 0.60, 1.20);
  SlotPad('SH2',  4.32, 2.60, 1.10, 1.70, 0.60, 1.20);
  SlotPad('SH3', -4.32, 6.40, 1.10, 1.70, 0.60, 1.20);
  SlotPad('SH4',  4.32, 6.40, 1.10, 1.70, 0.60, 1.20);
  SLine(-5.10, 0.25, -5.10, 7.50, SW, eTopOverlay);
  SLine( 5.10, 0.25,  5.10, 7.50, SW, eTopOverlay);
  SLine(-5.10, 7.50,  5.10, 7.50, SW, eTopOverlay);
  Assy(-4.47, 0.0, 4.47, 6.78);
  SLine(-6.0, 0.0, 6.0, 0.0, CW, eMechanical13);
  Courtyard(-5.45, 0.0, 5.45, 7.80);
  EndFp;
end;

procedure MakeHeader(N : Integer);
var I : Integer; Yb : Double;
begin
  NewFp('PinHeader_1x0' + IntToStr(N) + '_P2.54mm_Vertical', 'Wurth WR-PHD 6130' + '0' + IntToStr(N) + '11121 1x' + IntToStr(N) + ' 2.54 mm vertical THT. Hole 1.10 (WE recommended), pad 1.70. Origin = pin 1, pins run -Y.', 8.5);
  for I := 1 to N do ThPad(IntToStr(I), 0, -(I - 1) * 2.54, 1.70, 1.70, 1.10, I = 1);
  Yb := -(N - 1) * 2.54 - 1.27;
  Box(-1.27, 1.27, 1.27, Yb, SW, eTopOverlay);
  SLine(-1.65, 0.90, -1.65, -0.90, SW, eTopOverlay);
  Assy(-1.27, 1.27, 1.27, Yb);
  Courtyard(-1.90, 1.60, 1.60, Yb - 0.33);
  EndFp;
end;

procedure MakeABM3B;
begin
  NewFp('XTAL_Abracon_ABM3B_5.0x3.2mm', 'Abracon ABM3B (Rev U) recommended land: 1.80x1.20 pads at X+/-2.00 Y+/-1.20. Top view 1 LL, 2 LR, 3 UR, 4 UL. Crystal 1-3, 2/4 case GND.', 1.1);
  SmdPad('1', -2.00, -1.20, 1.80, 1.20, False);
  SmdPad('2',  2.00, -1.20, 1.80, 1.20, False);
  SmdPad('3',  2.00,  1.20, 1.80, 1.20, False);
  SmdPad('4', -2.00,  1.20, 1.80, 1.20, False);
  Box(-3.15, -2.05, 3.15, 2.05, SW, eTopOverlay);
  Circ(-3.60, -1.20, 0.15, 0.20, eTopOverlay);
  Assy(-2.5, -1.6, 2.5, 1.6);
  Courtyard(-3.95, -2.35, 3.40, 2.35);
  EndFp;
end;

procedure MakeB3U;
begin
  NewFp('SW_Omron_B3U-1000P', 'Omron B3U-1000P top-actuated, no ground terminal. PCB pad 0.8x1.7, 4.2 outer / 2.6 inner (centres +/-1.70). Terminal 1 right, 2 left (top view).', 1.6);
  SmdPad('1',  1.70, 0, 0.80, 1.70, False);
  SmdPad('2', -1.70, 0, 0.80, 1.70, False);
  SLine(-1.55,  1.40, 1.55,  1.40, SW, eTopOverlay);
  SLine(-1.55, -1.40, 1.55, -1.40, SW, eTopOverlay);
  Circ(0, 0, 0.75, SW, eTopOverlay);
  Assy(-1.5, -1.25, 1.5, 1.25);
  Courtyard(-2.35, -1.65, 2.35, 1.65);
  EndFp;
end;

procedure MakeLED;
begin
  NewFp('LED_0603_LiteOn_LTST-C190', 'Lite-On LTST-C190 0603 LED. Suggested pads 0.8x0.8, 2.3 outer span (centres +/-0.75). Pad 1 = cathode (kit convention 1=K, 2=A); silk bar on cathode side.', 0.8);
  SmdPad('1', -0.75, 0, 0.80, 0.80, False);
  SmdPad('2',  0.75, 0, 0.80, 0.80, False);
  SLine(-1.50,  0.65, 0.95,  0.65, SW, eTopOverlay);
  SLine(-1.50, -0.65, 0.95, -0.65, SW, eTopOverlay);
  SLine(-1.50, -0.65, -1.50, 0.65, SW, eTopOverlay);
  Assy(-0.8, -0.4, 0.8, 0.4);
  SLine(-0.5, -0.4, -0.5, 0.4, CW, eMechanical13);
  Courtyard(-1.75, -0.90, 1.45, 0.90);
  EndFp;
end;

procedure MakeChip(Name, Desc : String; PX, PW, PH, BL, BW, H, SX, SY, CX, CY : Double);
begin
  NewFp(Name, Desc, H);
  SmdPad('1', -PX, 0, PW, PH, False);
  SmdPad('2',  PX, 0, PW, PH, False);
  SLine(-SX,  SY, SX,  SY, SW, eTopOverlay);
  SLine(-SX, -SY, SX, -SY, SW, eTopOverlay);
  Assy(-BL / 2, -BW / 2, BL / 2, BW / 2);
  Courtyard(-CX, -CY, CX, CY);
  EndFp;
end;

procedure MakeTP;
begin
  NewFp('TestPoint_Pad_D1.5mm', 'Top exposed copper probe pad D1.5. No paste: PCB rule PasteMask_TestPoints (expansion -0.8 mm). Mask opening by rule.', 0);
  TpPad('1', 1.5);
  Circ(0, 0, 1.05, SW, eTopOverlay);
  Courtyard(-1.25, -1.25, 1.25, 1.25);
  EndFp;
end;

procedure DumpLib(FName : String);
var It : IPCB_LibraryIterator; Comp : IPCB_LibComponent; GI : IPCB_GroupIterator; O : IPCB_Primitive;
    P : IPCB_Pad; SL : TStringList; NP : Integer; S : String;
begin
  SL := TStringList.Create;
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do
  begin
    NP := 0;
    SL.Add('FOOTPRINT ' + Comp.Name + ' height=' + FloatToStr(CoordToMMs(Comp.Height)));
    GI := Comp.GroupIterator_Create;
    GI.AddFilter_ObjectSet(MkSet(ePadObject));
    O := GI.FirstPCBObject;
    while O <> nil do
    begin
      P := O;
      Inc(NP);
      S := '  pad ' + P.Name + ' x=' + FormatFloat('0.000', CoordToMMs(P.X - XO)) + ' y=' + FormatFloat('0.000', CoordToMMs(P.Y - YO)) +
           ' sx=' + FormatFloat('0.000', CoordToMMs(P.TopXSize)) + ' sy=' + FormatFloat('0.000', CoordToMMs(P.TopYSize)) +
           ' hole=' + FormatFloat('0.000', CoordToMMs(P.HoleSize)) + ' holeW=' + FormatFloat('0.000', CoordToMMs(P.HoleWidth)) +
           ' holeType=' + IntToStr(P.HoleType) + ' holeRot=' + FloatToStr(P.HoleRotation) + ' layer=' + Layer2String(P.Layer) +
           ' plated=' + BoolToStr(P.Plated, True) + ' shape=' + IntToStr(P.TopShape) + ' rot=' + FloatToStr(P.Rotation);
      SL.Add(S);
      O := GI.NextPCBObject;
    end;
    Comp.GroupIterator_Destroy(GI);
    SL.Add('  pads=' + IntToStr(NP));
    Comp := It.NextPCBObject;
  end;
  Lib.LibraryIterator_Destroy(It);
  SL.SaveToFile(FName);
  SL.Free;
end;

procedure BuildPcbLib;
var Doc : IServerDocument; It : IPCB_LibraryIterator; Comp : IPCB_LibComponent; OldList : TInterfaceList; I : Integer;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now));
  Doc := Client.GetDocumentByPath(LIBPATH);
  if Doc = nil then
  begin
    Doc := Client.OpenDocument('PCBLIB', LIBPATH);
  end;
  Client.ShowDocument(Doc);
  Lib := PCBServer.GetCurrentPCBLibrary;
  if Lib = nil then begin L('no current pcb library'); exit; end;
  XO := Lib.Board.XOrigin;
  YO := Lib.Board.YOrigin;
  L('origin ' + IntToStr(XO) + ',' + IntToStr(YO));

  { every footprint present before this run is replaced }
  OldList := TInterfaceList.Create;
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do
  begin
    L('existing ' + Comp.Name + ' -> renamed OLD_' + Comp.Name);
    OldList.Add(Comp);
    Comp := It.NextPCBObject;
  end;
  Lib.LibraryIterator_Destroy(It);
  { rename first: RemoveComponent matches by name, so old and new must not share names }
  for I := 0 to OldList.Count - 1 do
  begin
    Comp := OldList.Items[I];
    Comp.Name := 'OLD_' + Comp.Name;
  end;

  MakeLQFP64;
  MakeSOT25;
  MakeUSB4125;
  MakeHeader(5);
  MakeHeader(6);
  MakeHeader(4);
  MakeABM3B;
  MakeB3U;
  MakeLED;
  MakeChip('R_0603_1608Metric', 'Chip resistor 0603 (1608). Pads 0.95x0.95 at +/-0.825 (IPC-7351B nominal-based, hand-solder friendly).', 0.825, 0.95, 0.95, 1.6, 0.8, 0.55, 0.16, 0.735, 1.55, 0.75);
  MakeChip('C_0603_1608Metric', 'Chip capacitor 0603 (1608). Pads 0.95x0.95 at +/-0.825.', 0.825, 0.95, 0.95, 1.6, 0.8, 0.9, 0.16, 0.735, 1.55, 0.75);
  MakeChip('C_0805_2012Metric', 'Chip capacitor 0805 (2012). Pads 1.15x1.45 at +/-1.00.', 1.00, 1.15, 1.45, 2.0, 1.25, 1.35, 0.25, 0.98, 1.85, 1.00);
  MakeChip('C_1206_3216Metric', 'Chip capacitor 1206 (3216). Pads 1.25x1.80 at +/-1.50.', 1.50, 1.25, 1.80, 3.2, 1.6, 1.7, 0.60, 1.15, 2.40, 1.20);
  MakeTP;

  for I := 0 to OldList.Count - 1 do
  begin
    Comp := OldList.Items[I];
    L('removing old ' + Comp.Name);
    Lib.RemoveComponent(Comp);
  end;
  Lib.CurrentComponent := Lib.GetComponentByName('LQFP64_10x10mm_P0.5mm');
  Lib.Board.ViewManager_FullUpdate;
  Doc.Modified := True;
  L('save=' + BoolToStr(Doc.DoFileSave(''), True));
  DumpLib('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\readback_pcblib_before_reopen.txt');
  L('done');
end;


{ Build all footprints into a brand-new library document saved at TargetPath.
  The new document starts with one default footprint, removed by its unique name at the end. }
procedure BuildInto(TargetPath : String);
var Doc, OldDoc : IServerDocument; Comp, Def : IPCB_LibComponent; It : IPCB_LibraryIterator;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now) + ' target ' + TargetPath);
  OldDoc := Client.GetDocumentByPath(TargetPath);
  if OldDoc <> nil then
  begin
    OldDoc.Modified := False;
    Client.CloseDocument(OldDoc);
    L('closed existing editor for target');
  end;
  Doc := CreateNewFreeDocumentFromDocumentKind('PCBLIB');
  Doc.SetFileName(TargetPath);
  Client.ShowDocument(Doc);
  Lib := PCBServer.GetCurrentPCBLibrary;
  if Lib = nil then begin L('no current pcb library'); exit; end;
  XO := Lib.Board.XOrigin;
  YO := Lib.Board.YOrigin;
  L('origin ' + IntToStr(XO) + ',' + IntToStr(YO) + ' file ' + Lib.Board.FileName);
  { a footprint that is not the current one takes coordinates relative to its own origin }
  XO := 0;
  YO := 0;
  Def := nil;
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do begin L('default ' + Comp.Name); Def := Comp; Comp := It.NextPCBObject; end;
  Lib.LibraryIterator_Destroy(It);

  MakeLQFP64;
  MakeSOT25;
  MakeUSB4125;
  MakeHeader(5);
  MakeHeader(6);
  MakeHeader(4);
  MakeABM3B;
  MakeB3U;
  MakeLED;
  MakeChip('R_0603_1608Metric', 'Chip resistor 0603 (1608). Pads 0.95x0.95 at +/-0.825 (IPC-7351B nominal-based, hand-solder friendly).', 0.825, 0.95, 0.95, 1.6, 0.8, 0.55, 0.16, 0.735, 1.55, 0.75);
  MakeChip('C_0603_1608Metric', 'Chip capacitor 0603 (1608). Pads 0.95x0.95 at +/-0.825.', 0.825, 0.95, 0.95, 1.6, 0.8, 0.9, 0.16, 0.735, 1.55, 0.75);
  MakeChip('C_0805_2012Metric', 'Chip capacitor 0805 (2012). Pads 1.15x1.45 at +/-1.00.', 1.00, 1.15, 1.45, 2.0, 1.25, 1.35, 0.25, 0.98, 1.85, 1.00);
  MakeChip('C_1206_3216Metric', 'Chip capacitor 1206 (3216). Pads 1.25x1.80 at +/-1.50.', 1.50, 1.25, 1.80, 3.2, 1.6, 1.7, 0.60, 1.15, 2.40, 1.20);
  MakeTP;
  if Def <> nil then
  begin
    L('removing default ' + Def.Name);
    Lib.RemoveComponent(Def);
  end;
  Lib.CurrentComponent := Lib.GetComponentByName('LQFP64_10x10mm_P0.5mm');
  Lib.Board.ViewManager_FullUpdate;
  Doc.Modified := True;
  L('save=' + BoolToStr(Doc.DoFileSave(''), True));
  L('in-session LQFP64 primitives=' + IntToStr(CountGroup(Lib.GetComponentByName('LQFP64_10x10mm_P0.5mm'))));
  L('done');
end;

procedure BuildScratch;
begin
  BuildInto('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\scratch_fp.PcbLib');
end;

procedure BuildProjectLib;
begin
  BuildInto(LIBPATH);
end;

{ Gate 01: close and reopen the saved library, then read it back }
procedure ReopenPcbLib;
var Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  L('reopen start ' + DateTimeToStr(Now));
  Doc := Client.GetDocumentByPath(LIBPATH);
  if Doc <> nil then
  begin
    Client.CloseDocument(Doc);
    L('closed');
  end;
  Doc := Client.OpenDocument('PCBLIB', LIBPATH);
  Client.ShowDocument(Doc);
  Lib := PCBServer.GetCurrentPCBLibrary;
  XO := Lib.Board.XOrigin;
  YO := Lib.Board.YOrigin;
  DumpLib('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\readback_pcblib_after_reopen.txt');
  L('reopen done');
end;
