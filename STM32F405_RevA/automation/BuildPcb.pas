{ PCB set-up for STM32F405_RevA.PcbDoc: readback, outline, holes, rules, placement.
  Units mm. Board coordinates are relative to the board origin (lower-left corner). }
var
  LogSL : TStringList;
  Board : IPCB_Board;
  OX, OY : Integer;

const
  BASE  = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';
  LOGF  = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_pcb.txt';
  PCBDOC = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc';

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

procedure StartLog(Title : String);
begin
  LogSL := TStringList.Create;
  if FileExists(LOGF) then LogSL.LoadFromFile(LOGF);
  L('=== ' + Title + ' ' + DateTimeToStr(Now));
end;

function MM(V : Double) : Integer;
begin
  Result := MMsToCoord(V);
end;

function F2(V : Double) : String;
begin
  Result := FormatFloat('0.000', V);
end;

function CX(V : Integer) : String;
begin
  Result := F2(CoordToMMs(V - OX));
end;

function CY(V : Integer) : String;
begin
  Result := F2(CoordToMMs(V - OY));
end;

function OpenBoard : Boolean;
var Doc : IServerDocument;
begin
  Result := False;
  Doc := Client.OpenDocument('PCB', PCBDOC);
  if Doc = nil then begin L('ERROR cannot open pcbdoc'); exit; end;
  Client.ShowDocument(Doc);
  Board := PCBServer.GetPCBBoardByPath(PCBDOC);
  if Board = nil then Board := PCBServer.GetCurrentPCBBoard;
  if Board = nil then begin L('ERROR no board'); exit; end;
  OX := Board.XOrigin; OY := Board.YOrigin;
  Result := True;
end;

procedure SaveBoard;
var Doc : IServerDocument;
begin
  Doc := Client.GetDocumentByPath(PCBDOC);
  Doc.Modified := True;
  L('save=' + BoolToStr(Doc.DoFileSave(''), True));
end;

procedure PcbInfo;
var It : IPCB_BoardIterator; O : IPCB_Primitive; Cmp : IPCB_Component; R : TCoordRect; N, NR : Integer; Rl : IPCB_Rule;
begin
  StartLog('PcbInfo');
  if not OpenBoard then exit;
  L('origin abs (mm) ' + F2(CoordToMMs(OX)) + ', ' + F2(CoordToMMs(OY)));
  R := Board.BoardOutline.BoundingRectangle;
  L('outline points=' + IntToStr(Board.BoardOutline.PointCount) + ' bbox ' + CX(R.Left) + ',' + CY(R.Bottom) + ' .. ' + CX(R.Right) + ',' + CY(R.Top));
  N := 0;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eComponentObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  Cmp := It.FirstPCBObject;
  while Cmp <> nil do
  begin
    Inc(N);
    L('comp ' + Cmp.Name.Text + ' fp=' + Cmp.Pattern + ' at ' + CX(Cmp.X) + ',' + CY(Cmp.Y) + ' rot=' + F2(Cmp.Rotation) + ' layer=' + Layer2String(Cmp.Layer));
    Cmp := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  L('components=' + IntToStr(N));
  NR := 0;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eRuleObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  Rl := It.FirstPCBObject;
  while Rl <> nil do
  begin
    Inc(NR);
    L('rule ' + IntToStr(Rl.RuleKind) + ' "' + Rl.Name + '" scope1=' + Rl.Scope1Expression + ' scope2=' + Rl.Scope2Expression + ' : ' + Rl.GetState_DataSummaryString);
    Rl := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  L('rules=' + IntToStr(NR));
  N := 0;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eNetObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do begin Inc(N); O := It.NextPCBObject; end;
  Board.BoardIterator_Destroy(It);
  L('nets=' + IntToStr(N));

end;

{ pad -> net list straight from the PCB copper objects (ECO transfer check) }
procedure PadNets;
var It : IPCB_BoardIterator; P : IPCB_Pad; SL : TStringList; NetName, Ref : String;
begin
  StartLog('PadNets');
  if not OpenBoard then exit;
  SL := TStringList.Create;
  SL.Add('Ref,Pin,Net');
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(ePadObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  P := It.FirstPCBObject;
  while P <> nil do
  begin
    if P.InComponent then
    begin
      Ref := P.Component.Name.Text;
      if P.Net <> nil then NetName := P.Net.Name else NetName := '';
      if NetName <> '' then SL.Add(Ref + ',' + P.Name + ',' + NetName);
    end;
    P := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  SL.SaveToFile(BASE + 'evidence\G08_pcb_pad_nets_after_ECO.csv');
  L('pad rows=' + IntToStr(SL.Count - 1));
end;

{ ---------- board set-up ---------- }

procedure MechLine(X1, Y1, X2, Y2 : Double);
var T : IPCB_Track;
begin
  T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
  T.X1 := OX + MM(X1); T.Y1 := OY + MM(Y1); T.X2 := OX + MM(X2); T.Y2 := OY + MM(Y2);
  T.Layer := eMechanical1;
  T.Width := MM(0.1);
  Board.AddPCBObject(T);
  T.Selected := True;
end;

procedure MechArc(XC, YC, R, A1, A2 : Double);
var A : IPCB_Arc;
begin
  A := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);
  A.XCenter := OX + MM(XC); A.YCenter := OY + MM(YC);
  A.Radius := MM(R);
  A.StartAngle := A1; A.EndAngle := A2;
  A.Layer := eMechanical1;
  A.LineWidth := MM(0.1);
  Board.AddPCBObject(A);
  A.Selected := True;
end;

procedure MountHole(Nm : String; X, Y : Double);
var P : IPCB_Pad;
begin
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.X := OX + MM(X); P.Y := OY + MM(Y);
  P.Mode := ePadMode_Simple;
  P.Layer := eMultiLayer;
  P.TopShape := eRounded;
  P.TopXSize := MM(3.2); P.TopYSize := MM(3.2);
  P.HoleSize := MM(3.2);
  P.Plated := False;
  P.Name := Nm;
  Board.AddPCBObject(P);
end;

procedure Outline;
var W, H, R : Double; BR : TCoordRect;
begin
  StartLog('Outline');
  if not OpenBoard then exit;
  { origin at the lower-left corner of the existing default sheet area }
  Board.XOrigin := MM(25.4); Board.YOrigin := MM(25.4);
  OX := Board.XOrigin; OY := Board.YOrigin;
  W := 78.0; H := 52.0; R := 2.5;
  PCBServer.PreProcess;
  Board.SelectedObjects_Clear;
  MechLine(R, 0, W - R, 0);
  MechLine(W, R, W, H - R);
  MechLine(W - R, H, R, H);
  MechLine(0, H - R, 0, R);
  MechArc(W - R, R, R, 270, 360);
  MechArc(W - R, H - R, R, 0, 90);
  MechArc(R, H - R, R, 90, 180);
  MechArc(R, R, R, 180, 270);
  PCBServer.PostProcess;
  ResetParameters;
  AddStringParameter('Mode', 'BOARDOUTLINE_FROM_SEL_PRIMS');
  RunProcess('PCB:PlaceBoardOutline');
  Board.SelectedObjects_Clear;
  BR := Board.BoardOutline.BoundingRectangle;
  L('outline points=' + IntToStr(Board.BoardOutline.PointCount) + ' bbox ' + CX(BR.Left) + ',' + CY(BR.Bottom) + ' .. ' + CX(BR.Right) + ',' + CY(BR.Top));
  PCBServer.PreProcess;
  MountHole('MH1', 4.2, 4.2);
  MountHole('MH2', 73.8, 4.2);
  MountHole('MH3', 4.2, 47.8);
  MountHole('MH4', 73.8, 47.8);
  PCBServer.PostProcess;
  L('holes placed');
  SaveBoard;
end;

procedure DumpStack;
var LS : IPCB_LayerStack_V7; Ly : IPCB_LayerObject_V7; S : String; N : Integer;
begin
  LS := Board.LayerStack_V7;
  Ly := LS.FirstLayer;
  N := 0;
  while (Ly <> nil) and (N < 20) do
  begin
    S := '  layer ' + Ly.Name + ' id=' + IntToStr(Ly.LayerID) + ' cu=' + F2(CoordToMMs(Ly.CopperThickness));
    if (Ly.LayerID = eInternalPlane1) or (Ly.LayerID = eInternalPlane2) then S := S + ' net=' + Ly.NetName + ' pullback=' + F2(CoordToMMs(Ly.PullBackDistance));
    L(S);
    Ly := LS.NextLayer(Ly);
    Inc(N);
  end;
  L('  signal layers=' + IntToStr(LS.SignalLayerCount) + ' in stack=' + IntToStr(LS.LayersInStackCount));
end;

procedure Stack;
var LS : IPCB_LayerStack_V7; P1, P2 : IPCB_InternalPlane;
begin
  StartLog('Stack');
  if not OpenBoard then exit;
  DumpStack;
  LS := Board.LayerStack_V7;
  LS.InsertLayer(eInternalPlane1);
  L('  inserted plane 1');
  LS.InsertLayer(eInternalPlane2);
  L('  inserted plane 2');
  P1 := LS.LayerObject[eInternalPlane1];
  P2 := LS.LayerObject[eInternalPlane2];
  P1.Name := 'L2_GND'; P1.NetName := 'GND'; P1.PullBackDistance := MM(0.5);
  P2.Name := 'L3_VDD_3V3'; P2.NetName := 'VDD_3V3'; P2.PullBackDistance := MM(0.5);
  L('  planes named');
  DumpStack;
  SaveBoard;
end;

function FindRule(Nm : String) : IPCB_Rule;
var It : IPCB_BoardIterator; R : IPCB_Rule;
begin
  Result := nil;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eRuleObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  R := It.FirstPCBObject;
  while R <> nil do
  begin
    if R.Name = Nm then Result := R;
    R := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
end;

procedure SetSliver;
var R : IPCB_Rule; RS : IPCB_MinimumSolderMaskSliverRule;
begin
  R := FindRule('MinimumSolderMaskSliver');
  if R = nil then begin L('sliver rule not found'); exit; end;
  L('sliver rule kind=' + IntToStr(R.RuleKind) + ' ' + R.GetState_DataSummaryString);
  RS := R;
  RS.MinSolderMaskSliver := MM(0.10);
  L('MinimumSolderMaskSliver: ' + R.GetState_DataSummaryString);
end;

procedure Rules;
var R : IPCB_Rule; Wd : IPCB_MaxMinWidthConstraint; Pm : IPCB_PasteMaskExpansionRule; Old : IPCB_Rule;
const PWR = '(InNet(''VBUS_5V'') or InNet(''VDD_3V3'') or InNet(''GND''))';
      TPS = 'HasFootprint(''TestPoint_Pad_D1.5mm'')';
begin
  StartLog('Rules');
  if not OpenBoard then exit;
  PCBServer.PreProcess;
  R := FindRule('Clearance'); R.Gap := MM(0.20); L('Clearance: ' + R.GetState_DataSummaryString);
  R := FindRule('Width');
  R.Scope1Expression := 'not ' + PWR;
  R.SetState_MinWidth(eTopLayer, MM(0.20)); R.SetState_FavoredWidth(eTopLayer, MM(0.20)); R.SetState_MaxWidth(eTopLayer, MM(0.80));
  R.SetState_MinWidth(eBottomLayer, MM(0.20)); R.SetState_FavoredWidth(eBottomLayer, MM(0.20)); R.SetState_MaxWidth(eBottomLayer, MM(0.80));
  L('Width (signal): ' + R.Scope1Expression + ' ' + R.GetState_DataSummaryString);
  Old := FindRule('Width_Power');
  if Old <> nil then Board.RemovePCBObject(Old);
  Wd := PCBServer.PCBRuleFactory(eRule_MaxMinWidth);
  Wd.Name := 'Width_Power';
  Wd.Comment := 'Power nets 0.5 preferred, 0.8 max; 0.30 minimum only for the U1 LQFP pin escapes (pad width 0.30)';
  Wd.Scope1Expression := PWR;
  Wd.SetState_MinWidth(eTopLayer, MM(0.30)); Wd.SetState_FavoredWidth(eTopLayer, MM(0.50)); Wd.SetState_MaxWidth(eTopLayer, MM(0.80));
  Wd.SetState_MinWidth(eBottomLayer, MM(0.30)); Wd.SetState_FavoredWidth(eBottomLayer, MM(0.50)); Wd.SetState_MaxWidth(eBottomLayer, MM(0.80));
  Board.AddPCBObject(Wd);
  L('Width_Power: ' + Wd.Scope1Expression + ' ' + Wd.GetState_DataSummaryString);
  R := FindRule('RoutingVias');
  R.MinWidth := MM(0.60); R.MaxWidth := MM(0.60); R.PreferedWidth := MM(0.60);
  R.MinHoleWidth := MM(0.30); R.MaxHoleWidth := MM(0.30); R.PreferedHoleWidth := MM(0.30);
  L('RoutingVias: ' + R.GetState_DataSummaryString);
  R := FindRule('HoleSize'); R.MinLimit := MM(0.25); R.MaxLimit := MM(3.30); L('HoleSize: ' + R.GetState_DataSummaryString);
  R := FindRule('SolderMaskExpansion'); R.Expansion := MM(0.05); L('SolderMaskExpansion: ' + R.GetState_DataSummaryString);
  SetSliver;
  R := FindRule('PasteMaskExpansion'); R.Scope1Expression := 'not ' + TPS; L('PasteMaskExpansion: ' + R.Scope1Expression + ' ' + R.GetState_DataSummaryString);
  Old := FindRule('PasteMask_TestPoints');
  if Old <> nil then Board.RemovePCBObject(Old);
  Pm := PCBServer.PCBRuleFactory(eRule_PasteMaskExpansion);
  Pm.Name := 'PasteMask_TestPoints';
  Pm.Comment := 'Probe pads: no solder paste';
  Pm.Scope1Expression := TPS;
  Pm.Expansion := MM(-0.80);
  Board.AddPCBObject(Pm);
  L('PasteMask_TestPoints: ' + Pm.Scope1Expression + ' ' + Pm.GetState_DataSummaryString);
  PCBServer.PostProcess;
  SaveBoard;
end;

procedure SaveOnly;
begin
  StartLog('SaveOnly');
  if not OpenBoard then exit;
  SaveBoard;
end;

procedure SaveViaProcess;
var Doc : IServerDocument;
begin
  StartLog('SaveViaProcess');
  if not OpenBoard then exit;
  Doc := Client.GetDocumentByPath(PCBDOC);
  L('modified=' + BoolToStr(Doc.Modified, True) + ' kind=' + Doc.Kind + ' file=' + Doc.FileName);
  ResetParameters;
  AddStringParameter('ObjectKind', 'FocusedDocument');
  RunProcess('WorkspaceManager:SaveObject');
  L('after save modified=' + BoolToStr(Doc.Modified, True));
end;

{ close a PreProcess left open by an aborted script, then save }
procedure EndOpenCommand;
begin
  StartLog('EndOpenCommand');
  if not OpenBoard then exit;
  PCBServer.PostProcess;
  L('postprocess done');
  SaveBoard;
end;

procedure RunDrc;
var F : String;
begin
  StartLog('RunDrc');
  if not OpenBoard then exit;
  F := BASE + 'evidence\G12_DRC_report.html';
  Board.RunBatchDesignRuleCheck(F, 1, False, False);
  L('drc done -> ' + F + ' exists=' + BoolToStr(FileExists(F), True));
end;

procedure NetDiag;
var It : IPCB_BoardIterator; O : IPCB_Primitive; NT, NN, NV, NVN : Integer;
begin
  StartLog('NetDiag');
  if not OpenBoard then exit;
  NT := 0; NN := 0; NV := 0; NVN := 0;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do
  begin
    if not O.InComponent then
    begin
      if O.ObjectId = eTrackObject then begin Inc(NT); if O.Net <> nil then Inc(NN); end
      else begin Inc(NV); if O.Net <> nil then Inc(NVN); end;
      if (NT = 1) and (O.ObjectId = eTrackObject) then
        if O.Net <> nil then L('  first track net=' + O.Net.Name) else L('  first track net=nil, InNet=' + BoolToStr(O.InNet, True));
    end;
    O := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  L('tracks=' + IntToStr(NT) + ' with net=' + IntToStr(NN) + ' vias=' + IntToStr(NV) + ' with net=' + IntToStr(NVN));
end;

procedure PlaneCount;
var It : IPCB_BoardIterator; O : IPCB_Primitive; Vv : IPCB_Via; Pd : IPCB_Pad; NG, NV, CG, CV : Integer; Nm : String;
begin
  NG := 0; NV := 0; CG := 0; CV := 0;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eViaObject, ePadObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do
  begin
    if (O.Net <> nil) and ((O.ObjectId = eViaObject) or (O.Layer = eMultiLayer)) then
    begin
      Nm := O.Net.Name;
      if Nm = 'GND' then begin Inc(NG); if O.IsConnectedToPlane[eInternalPlane1] then Inc(CG); end;
      if Nm = 'VDD_3V3' then begin Inc(NV); if O.IsConnectedToPlane[eInternalPlane2] then Inc(CV); end;
    end;
    O := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  L('GND through-objects=' + IntToStr(NG) + ' connected to L2=' + IntToStr(CG) + '; VDD_3V3 through-objects=' + IntToStr(NV) + ' connected to L3=' + IntToStr(CV));
end;

procedure PlaneFix;
begin
  StartLog('PlaneFix');
  if not OpenBoard then exit;
  L('before: IP1 net=' + Board.InternalPlane1NetName + ' IP2 net=' + Board.InternalPlane2NetName);
  PlaneCount;
  PCBServer.PreProcess;
  try
    Board.InternalPlane1NetName := 'GND';
    Board.InternalPlane2NetName := 'VDD_3V3';
    Board.InvalidatePlane(eInternalPlane1);
    Board.InvalidatePlane(eInternalPlane2);
    Board.ValidateInvalidPlanes;
    Board.ConnectivelyValidateNets;
  finally
    PCBServer.PostProcess;
  end;
  L('after: IP1 net=' + Board.InternalPlane1NetName + ' IP2 net=' + Board.InternalPlane2NetName);
  PlaneCount;
  SaveBoard;
end;

procedure MasterDump;
var MS : IPCB_MasterLayerStack; S : String; SL : TStringList;
begin
  StartLog('MasterDump');
  if not OpenBoard then exit;
  MS := Board.MasterLayerStack;
  S := '';
  MS.Export_ToParameters(S);
  L('substacks=' + IntToStr(MS.SubstackCount) + ' len=' + IntToStr(Length(S)));
  SL := TStringList.Create;
  SL.Text := S;
  SL.SaveToFile(BASE + 'automation\master_stack_params.txt');
  SL.Free;
end;

procedure SilkPrep;
var It : IPCB_BoardIterator; C : IPCB_Component; N : Integer;
begin
  StartLog('SilkPrep');
  if not OpenBoard then exit;
  N := 0;
  PCBServer.PreProcess;
  try
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eComponentObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    C := It.FirstPCBObject;
    while C <> nil do
    begin
      C.BeginModify;
      C.NameOn := True;
      C.CommentOn := False;
      C.Name.BeginModify;
      C.Name.UseTTFonts := False;
      C.Name.Size := MM(0.8);
      C.Name.Width := MM(0.15);
      C.Name.EndModify;
      C.EndModify;
      Inc(N);
      C := It.NextPCBObject;
    end;
    Board.BoardIterator_Destroy(It);
  finally
    PCBServer.PostProcess;
  end;
  L('designators resized ' + IntToStr(N));
  SaveBoard;
end;

function RX(V : Integer) : String; begin Result := F2(CoordToMMs(V - OX)); end;
function RY(V : Integer) : String; begin Result := F2(CoordToMMs(V - OY)); end;
function F3(V : Double) : String; begin Result := FormatFloat('0.000', V); end;
function RX3(V : Integer) : String; begin Result := F3(CoordToMMs(V - OX)); end;
function RY3(V : Integer) : String; begin Result := F3(CoordToMMs(V - OY)); end;

procedure DumpPrim(SL : TStringList; Own : String; O : IPCB_Primitive);
var T : IPCB_Track; A : IPCB_Arc; X : IPCB_Text; R : TCoordRect; Ly : String;
begin
  if O.Layer = eTopOverlay then Ly := 'TO' else if O.Layer = eBottomOverlay then Ly := 'BO' else exit;
  if O.ObjectId = eTrackObject then
  begin
    T := O;
    SL.Add('track,' + Own + ',' + Ly + ',' + RX3(T.X1) + ',' + RY3(T.Y1) + ',' + RX3(T.X2) + ',' + RY3(T.Y2) + ',' + F3(CoordToMMs(T.Width)));
  end
  else if O.ObjectId = eArcObject then
  begin
    A := O;
    SL.Add('arc,' + Own + ',' + Ly + ',' + RX3(A.XCenter) + ',' + RY3(A.YCenter) + ',' + F3(CoordToMMs(A.Radius)) + ',' + F3(A.StartAngle) + ',' + F3(A.EndAngle) + ',' + F3(CoordToMMs(A.LineWidth)));
  end
  else if O.ObjectId = eTextObject then
  begin
    X := O;
    R := X.BoundingRectangle;
    SL.Add('text,' + Own + ',' + Ly + ',' + RX3(R.Left) + ',' + RY3(R.Bottom) + ',' + RX3(R.Right) + ',' + RY3(R.Top) + ',' + X.Text + ',' + RX3(X.XLocation) + ',' + RY3(X.YLocation) + ',' + F3(X.Rotation));
  end;
end;

procedure DumpSilk;
var It : IPCB_BoardIterator; GI : IPCB_GroupIterator; C : IPCB_Component; O : IPCB_Primitive; SL : TStringList;
begin
  StartLog('DumpSilk');
  if not OpenBoard then exit;
  SL := TStringList.Create;
  SL.Add('kind,owner,layer,a,b,c,d,e,f,g');
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eComponentObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  C := It.FirstPCBObject;
  while C <> nil do
  begin
    GI := C.GroupIterator_Create;
    GI.AddFilter_ObjectSet(MkSet(eTrackObject, eArcObject));
    O := GI.FirstPCBObject;
    while O <> nil do begin DumpPrim(SL, C.Name.Text, O); O := GI.NextPCBObject; end;
    C.GroupIterator_Destroy(GI);
    if C.NameOn then DumpPrim(SL, C.Name.Text + '#name', C.Name);
    C := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eTrackObject, eArcObject, eTextObject));
  It.AddFilter_LayerSet(MkSet(eTopOverlay, eBottomOverlay));
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do begin if not O.InComponent then DumpPrim(SL, 'free', O); O := It.NextPCBObject; end;
  Board.BoardIterator_Destroy(It);
  SL.SaveToFile(BASE + 'automation\silk_dump.csv');
  L('silk rows ' + IntToStr(SL.Count - 1));
  SL.Free;
end;

procedure SilkRules;
var R : IPCB_Rule; RM : IPCB_SilkToSolderMaskClearanceRule; RS : IPCB_SilkToSilkClearanceRule;
begin
  StartLog('SilkRules');
  if not OpenBoard then exit;
  R := FindRule('SilkToSolderMaskClearance');
  if R <> nil then
  begin
    RM := R; R.BeginModify; RM.SilkToMaskGap := MM(0.15);
    RM.Comment := 'Typical fab capability 0.15 mm (confirm with chosen fab)'; R.EndModify;
    L('silk to mask = ' + F2(CoordToMMs(RM.SilkToMaskGap)));
  end;
  R := FindRule('SilkToSilkClearance');
  if R <> nil then
  begin
    RS := R; R.BeginModify; RS.SilkToSilkClearance := MM(0.15);
    RS.Comment := 'Legibility minimum 0.15 mm'; R.EndModify;
    L('silk to silk = ' + F2(CoordToMMs(RS.SilkToSilkClearance)));
  end;
  SaveBoard;
end;

procedure DesTest;
var C : IPCB_Component;
begin
  StartLog('DesTest');
  if not OpenBoard then exit;
  C := Board.GetPcbComponentByRefDes('U1');
  L('before name at ' + RX3(C.Name.XLocation) + ',' + RY3(C.Name.YLocation) + ' autopos=' + IntToStr(C.NameAutoPosition));
  PCBServer.PreProcess;
  try
    C.NameAutoPosition := eAutoPos_Manual;
    C.Name.BeginModify;
    C.Name.MoveToXY(OX + MM(36.14), OY + MM(25.6));
    C.Name.EndModify;
    C.Name.GraphicallyInvalidate;
  finally
    PCBServer.PostProcess;
  end;
  L('after name at ' + RX3(C.Name.XLocation) + ',' + RY3(C.Name.YLocation) + ' autopos=' + IntToStr(C.NameAutoPosition) + ' manual=' + IntToStr(eAutoPos_Manual));
end;

procedure TentVias;
var It : IPCB_BoardIterator; V : IPCB_Via; N, T0, T1 : Integer;
begin
  StartLog('TentVias');
  if not OpenBoard then exit;
  N := 0; T0 := 0; T1 := 0;
  PCBServer.PreProcess;
  try
    It := Board.BoardIterator_Create;
    It.AddFilter_ObjectSet(MkSet(eViaObject));
    It.AddFilter_LayerSet(AllLayers);
    It.AddFilter_Method(eProcessAll);
    V := It.FirstPCBObject;
    while V <> nil do
    begin
      Inc(N);
      if V.IsTenting_Top then Inc(T0);
      V.BeginModify;
      V.IsTenting := True;
      V.IsTenting_Top := True;
      V.IsTenting_Bottom := True;
      V.EndModify;
      V.GraphicallyInvalidate;
      if V.IsTenting_Top and V.IsTenting_Bottom then Inc(T1);
      V := It.NextPCBObject;
    end;
    Board.BoardIterator_Destroy(It);
  finally
    PCBServer.PostProcess;
  end;
  L('vias=' + IntToStr(N) + ' tented_before=' + IntToStr(T0) + ' tented_after=' + IntToStr(T1));
  SaveBoard;
end;

procedure ViaMaskRule;
var R : IPCB_Rule; Old : IPCB_Rule; Sm : IPCB_SolderMaskExpansionRule;
begin
  StartLog('ViaMaskRule');
  if not OpenBoard then exit;
  PCBServer.PreProcess;
  try
    R := FindRule('SolderMaskExpansion');
    R.BeginModify; R.Scope1Expression := 'not IsVia'; R.EndModify;
    L('SolderMaskExpansion: ' + R.Scope1Expression + ' ' + R.GetState_DataSummaryString);
    Old := FindRule('SolderMask_Vias_Tented');
    if Old <> nil then Board.RemovePCBObject(Old);
    Sm := PCBServer.PCBRuleFactory(eRule_SolderMaskExpansion);
    Sm.Name := 'SolderMask_Vias_Tented';
    Sm.Comment := 'Vias covered by mask (no opening): -0.30 mm on a 0.60 mm via';
    Sm.Scope1Expression := 'IsVia';
    Sm.Expansion := MM(-0.30);
    Board.AddPCBObject(Sm);
    L('SolderMask_Vias_Tented: ' + Sm.Scope1Expression + ' ' + Sm.GetState_DataSummaryString);
  finally
    PCBServer.PostProcess;
  end;
  SaveBoard;
end;

procedure DumpCopper;
var It : IPCB_BoardIterator; O : IPCB_Primitive; T : IPCB_Track; V : IPCB_Via; SL : TStringList; Nt, Ly : String;
begin
  StartLog('DumpCopper');
  if not OpenBoard then exit;
  SL := TStringList.Create;
  SL.Add('kind,net,layer,x1,y1,x2,y2,width,tent_top,tent_bot');
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject, eArcObject));
  It.AddFilter_LayerSet(MkSet(eTopLayer, eBottomLayer, eMultiLayer));
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do
  begin
    if not O.InComponent then
    begin
      if O.Net <> nil then Nt := O.Net.Name else Nt := '';
      if O.ObjectId = eTrackObject then
      begin
        T := O;
        if T.Layer = eTopLayer then Ly := 'T' else if T.Layer = eBottomLayer then Ly := 'B' else Ly := IntToStr(T.Layer);
        SL.Add('track,' + Nt + ',' + Ly + ',' + RX3(T.X1) + ',' + RY3(T.Y1) + ',' + RX3(T.X2) + ',' + RY3(T.Y2) + ',' + F3(CoordToMMs(T.Width)) + ',,');
      end
      else if O.ObjectId = eViaObject then
      begin
        V := O;
        SL.Add('via,' + Nt + ',M,' + RX3(V.X) + ',' + RY3(V.Y) + ',' + F3(CoordToMMs(V.Size)) + ',' + F3(CoordToMMs(V.HoleSize)) + ',,' + BoolToStr(V.IsTenting_Top, True) + ',' + BoolToStr(V.IsTenting_Bottom, True));
      end
      else SL.Add('other,' + Nt + ',' + IntToStr(O.Layer) + ',,,,,,,');
    end;
    O := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  SL.SaveToFile(BASE + 'evidence\G13_copper_readback_after_reopen.csv');
  L('rows=' + IntToStr(SL.Count - 1));
  SL.Free;
end;

{ ==== GENERATED BELOW (layout.py) ==== }
{ generated by layout.py: component placement }
procedure PlaceAll;
var C : IPCB_Component; N : Integer;
begin
  StartLog('PlaceAll');
  if not OpenBoard then exit;
  N := 0;
  PCBServer.PreProcess;
  try
    C := Board.GetPcbComponentByRefDes('J1');
    if C = nil then L('ERROR missing J1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(0.0000), OY + MM(35.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R1');
    if C = nil then L('ERROR missing R1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(11.2000), OY + MM(35.9000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R2');
    if C = nil then L('ERROR missing R2') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(11.2000), OY + MM(34.1000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('U2');
    if C = nil then L('ERROR missing U2') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(14.5000), OY + MM(44.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C1');
    if C = nil then L('ERROR missing C1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(10.5000), OY + MM(42.9000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C2');
    if C = nil then L('ERROR missing C2') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(14.5500), OY + MM(47.2000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('U1');
    if C = nil then L('ERROR missing U1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(37.0000), OY + MM(26.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('Y1');
    if C = nil then L('ERROR missing Y1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 180; C.MoveToXY(OX + MM(24.5000), OY + MM(28.5000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C5');
    if C = nil then L('ERROR missing C5') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(26.5000), OY + MM(32.2000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C6');
    if C = nil then L('ERROR missing C6') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(23.9500), OY + MM(23.4000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R10');
    if C = nil then L('ERROR missing R10') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(28.6000), OY + MM(25.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C14');
    if C = nil then L('ERROR missing C14') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(28.4000), OY + MM(22.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C15');
    if C = nil then L('ERROR missing C15') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(26.6000), OY + MM(22.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C11');
    if C = nil then L('ERROR missing C11') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(30.2500), OY + MM(32.4000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C10');
    if C = nil then L('ERROR missing C10') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(33.5000), OY + MM(34.2000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R5');
    if C = nil then L('ERROR missing R5') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(35.2500), OY + MM(37.4000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C7');
    if C = nil then L('ERROR missing C7') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 180; C.MoveToXY(OX + MM(32.7750), OY + MM(16.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R8');
    if C = nil then L('ERROR missing R8') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(38.7500), OY + MM(17.3000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C12');
    if C = nil then L('ERROR missing C12') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(40.6500), OY + MM(17.2000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C8');
    if C = nil then L('ERROR missing C8') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(42.6000), OY + MM(17.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C9');
    if C = nil then L('ERROR missing C9') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(44.4000), OY + MM(31.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C13');
    if C = nil then L('ERROR missing C13') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(46.2500), OY + MM(31.9000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C3');
    if C = nil then L('ERROR missing C3') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(44.5000), OY + MM(38.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R6');
    if C = nil then L('ERROR missing R6') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 180; C.MoveToXY(OX + MM(39.5000), OY + MM(43.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R7');
    if C = nil then L('ERROR missing R7') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(35.4000), OY + MM(43.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R9');
    if C = nil then L('ERROR missing R9') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(44.0000), OY + MM(10.6000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('J2');
    if C = nil then L('ERROR missing J2') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(63.0000), OY + MM(47.5000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('J3');
    if C = nil then L('ERROR missing J3') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(63.0000), OY + MM(31.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('J4');
    if C = nil then L('ERROR missing J4') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(63.0000), OY + MM(12.5000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('SW1');
    if C = nil then L('ERROR missing SW1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(12.5000), OY + MM(10.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('C4');
    if C = nil then L('ERROR missing C4') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(16.2000), OY + MM(10.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R3');
    if C = nil then L('ERROR missing R3') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(19.0000), OY + MM(11.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('D1');
    if C = nil then L('ERROR missing D1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(19.0000), OY + MM(8.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('R4');
    if C = nil then L('ERROR missing R4') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 270; C.MoveToXY(OX + MM(23.0000), OY + MM(11.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('D2');
    if C = nil then L('ERROR missing D2') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 90; C.MoveToXY(OX + MM(23.0000), OY + MM(8.0000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('TP1');
    if C = nil then L('ERROR missing TP1') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(29.0000), OY + MM(4.5000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('TP2');
    if C = nil then L('ERROR missing TP2') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(35.0000), OY + MM(4.5000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('TP3');
    if C = nil then L('ERROR missing TP3') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(41.0000), OY + MM(4.5000)); C.EndModify; Inc(N); end;
    C := Board.GetPcbComponentByRefDes('TP4');
    if C = nil then L('ERROR missing TP4') else begin C.BeginModify; C.Layer := eTopLayer; C.Rotation := 0; C.MoveToXY(OX + MM(47.0000), OY + MM(4.5000)); C.EndModify; Inc(N); end;
  finally
    PCBServer.PostProcess;
  end;
  L('placed ' + IntToStr(N));
  SaveBoard;
end;

{ generated by layout.py: tracks and vias (hand-planned 45-degree routing) }
function NetObj(Nm : String) : IPCB_Net;
var It : IPCB_BoardIterator; N : IPCB_Net;
begin
  Result := nil;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eNetObject));
  It.AddFilter_LayerSet(AllLayers);
  It.AddFilter_Method(eProcessAll);
  N := It.FirstPCBObject;
  while N <> nil do
  begin
    if N.Name = Nm then Result := N;
    N := It.NextPCBObject;
  end;
  Board.BoardIterator_Destroy(It);
  if Result = nil then L('ERROR no net ' + Nm);
end;

procedure Tk(Net : String; Lay : Integer; W, X1, Y1, X2, Y2 : Double);
var T : IPCB_Track; Nn : IPCB_Net;
begin
  T := PCBServer.PCBObjectFactory(eTrackObject, eNoDimension, eCreate_Default);
  T.X1 := OX + MM(X1); T.Y1 := OY + MM(Y1); T.X2 := OX + MM(X2); T.Y2 := OY + MM(Y2);
  T.Layer := Lay; T.Width := MM(W);
  Nn := NetObj(Net);
  T.Net := Nn;
  Board.AddPCBObject(T);
  if Nn <> nil then Nn.AddPCBObject(T);
  PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, T.I_ObjectAddress);
end;

procedure Vi(Net : String; X, Y : Double);
var Vv : IPCB_Via; Nn : IPCB_Net;
begin
  Vv := PCBServer.PCBObjectFactory(eViaObject, eNoDimension, eCreate_Default);
  Vv.X := OX + MM(X); Vv.Y := OY + MM(Y); Vv.Size := MM(0.60); Vv.HoleSize := MM(0.30);
  Vv.LowLayer := eBottomLayer; Vv.HighLayer := eTopLayer; Vv.IsTenting_Top := True; Vv.IsTenting_Bottom := True;
  Nn := NetObj(Net);
  Vv.Net := Nn;
  Board.AddPCBObject(Vv);
  if Nn <> nil then Nn.AddPCBObject(Vv);
  PCBServer.SendMessageToRobots(Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, Vv.I_ObjectAddress);
end;

{ remove all free tracks and vias on copper (re-runnable) }
procedure ClearCopper;
var It : IPCB_BoardIterator; O : IPCB_Primitive; Lst : TInterfaceList; I : Integer;
begin
  Lst := TInterfaceList.Create;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eTrackObject, eViaObject, eArcObject));
  It.AddFilter_LayerSet(MkSet(eTopLayer, eBottomLayer, eMultiLayer));
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do begin if not O.InComponent then Lst.Add(O); O := It.NextPCBObject; end;
  Board.BoardIterator_Destroy(It);
  for I := 0 to Lst.Count - 1 do Board.RemovePCBObject(Lst.Items[I]);
  L('cleared copper objects ' + IntToStr(Lst.Count));
end;

procedure RouteAll;
begin
  StartLog('RouteAll');
  if not OpenBoard then exit;
  PCBServer.PreProcess;
  try
    ClearCopper;
    Tk('GND', eTopLayer, 0.50, 6.4800, 37.7500, 6.4800, 39.0000);
    Tk('GND', eTopLayer, 0.50, 6.4800, 32.2500, 6.4800, 31.0000);
    Tk('CC1', eTopLayer, 0.20, 6.4800, 35.5000, 9.6000, 35.5000);
    Tk('CC1', eTopLayer, 0.20, 9.6000, 35.5000, 10.0000, 35.9000);
    Tk('CC1', eTopLayer, 0.20, 10.0000, 35.9000, 10.3750, 35.9000);
    Tk('CC2', eTopLayer, 0.20, 6.4800, 34.5000, 9.6000, 34.5000);
    Tk('CC2', eTopLayer, 0.20, 9.6000, 34.5000, 10.0000, 34.1000);
    Tk('CC2', eTopLayer, 0.20, 10.0000, 34.1000, 10.3750, 34.1000);
    Tk('GND', eTopLayer, 0.50, 12.0250, 35.9000, 13.3000, 35.9000);
    Tk('GND', eTopLayer, 0.50, 12.0250, 34.1000, 13.3000, 34.1000);
    Tk('VBUS_5V', eTopLayer, 0.50, 6.4800, 36.5200, 8.4000, 36.5200);
    Tk('VBUS_5V', eTopLayer, 0.50, 6.4800, 33.4800, 8.4000, 33.4800);
    Tk('VBUS_5V', eBottomLayer, 0.50, 8.4000, 36.5200, 8.4000, 33.4800);
    Tk('VBUS_5V', eTopLayer, 0.50, 8.4000, 36.5200, 8.4000, 40.2000);
    Tk('VBUS_5V', eTopLayer, 0.50, 8.4000, 40.2000, 9.6000, 41.4000);
    Tk('VBUS_5V', eTopLayer, 0.50, 9.6000, 41.4000, 10.5000, 41.4000);
    Tk('VBUS_5V', eTopLayer, 0.50, 10.5000, 41.4000, 15.4500, 41.4000);
    Tk('VBUS_5V', eTopLayer, 0.50, 15.4500, 41.4000, 15.4500, 42.7500);
    Tk('VBUS_5V', eTopLayer, 0.50, 13.5500, 41.4000, 13.5500, 42.7500);
    Tk('VBUS_5V', eTopLayer, 0.50, 8.4000, 33.4800, 8.4000, 6.0000);
    Tk('VBUS_5V', eTopLayer, 0.50, 8.4000, 6.0000, 27.5000, 6.0000);
    Tk('VBUS_5V', eTopLayer, 0.50, 27.5000, 6.0000, 29.0000, 4.5000);
    Tk('GND', eTopLayer, 0.50, 14.5000, 42.7500, 14.5000, 44.0000);
    Tk('GND', eTopLayer, 0.50, 10.5000, 44.4000, 10.5000, 45.9000);
    Tk('VDD_3V3', eTopLayer, 0.50, 13.5500, 45.2500, 13.5500, 47.2000);
    Tk('VDD_3V3', eTopLayer, 0.50, 13.5500, 47.2000, 12.2000, 47.2000);
    Tk('GND', eTopLayer, 0.50, 15.5500, 47.2000, 16.9000, 47.2000);
    Tk('HSE_IN', eTopLayer, 0.20, 26.5000, 29.7000, 26.5000, 31.3750);
    Tk('HSE_IN', eTopLayer, 0.20, 26.5000, 29.7000, 28.8000, 29.7000);
    Tk('HSE_IN', eTopLayer, 0.20, 28.8000, 29.7000, 29.9500, 28.5500);
    Tk('HSE_IN', eTopLayer, 0.20, 29.9500, 28.5500, 29.9500, 27.7500);
    Tk('HSE_IN', eTopLayer, 0.20, 29.9500, 27.7500, 31.3000, 27.7500);
    Tk('GND', eTopLayer, 0.50, 26.5000, 33.0250, 26.5000, 34.3000);
    Tk('XTAL_OUT', eTopLayer, 0.20, 22.5000, 27.3000, 22.5000, 24.7750);
    Tk('XTAL_OUT', eTopLayer, 0.20, 22.5000, 24.7750, 28.6000, 24.7750);
    Tk('XTAL_OUT', eTopLayer, 0.20, 23.1250, 23.4000, 23.1250, 24.7750);
    Tk('GND', eTopLayer, 0.50, 24.7750, 23.4000, 24.7750, 22.0000);
    Tk('HSE_OUT', eTopLayer, 0.20, 28.6000, 26.4250, 28.6000, 27.2500);
    Tk('HSE_OUT', eTopLayer, 0.20, 28.6000, 27.2500, 31.3000, 27.2500);
    Tk('GND', eTopLayer, 0.50, 26.5000, 27.3000, 26.5000, 25.9000);
    Tk('GND', eTopLayer, 0.50, 22.5000, 29.7000, 20.9000, 29.7000);
    Tk('NRST', eTopLayer, 0.20, 31.3000, 26.7500, 30.4000, 26.7500);
    Tk('NRST', eTopLayer, 0.20, 30.4000, 26.7500, 29.9500, 26.4500);
    Tk('GND', eTopLayer, 0.30, 31.3000, 24.2500, 30.3000, 24.2500);
    Tk('GND', eTopLayer, 0.30, 30.3000, 24.2500, 29.9500, 24.5500);
    Tk('VDD_3V3', eTopLayer, 0.30, 31.3000, 23.7500, 28.9000, 23.7500);
    Tk('VDD_3V3', eTopLayer, 0.30, 28.9000, 23.7500, 28.4000, 23.4250);
    Tk('VDD_3V3', eTopLayer, 0.50, 28.4000, 23.4250, 26.6000, 23.4250);
    Tk('VDD_3V3', eTopLayer, 0.50, 28.4000, 23.4250, 29.4000, 22.4250);
    Tk('GND', eTopLayer, 0.50, 28.4000, 21.7750, 28.4000, 20.5000);
    Tk('GND', eTopLayer, 0.50, 26.6000, 21.6000, 26.6000, 20.3000);
    Tk('VDD_3V3', eTopLayer, 0.30, 31.3000, 29.7500, 30.2500, 29.7500);
    Tk('VDD_3V3', eTopLayer, 0.30, 30.2500, 29.7500, 30.2500, 31.5750);
    Tk('VDD_3V3', eTopLayer, 0.50, 30.2500, 31.5750, 31.6000, 31.5750);
    Tk('GND', eTopLayer, 0.50, 30.2500, 33.2250, 30.2500, 34.5000);
    Tk('VDD_3V3', eTopLayer, 0.30, 33.2500, 31.7000, 33.2500, 33.6250);
    Tk('VDD_3V3', eTopLayer, 0.30, 33.2500, 33.6250, 32.6750, 34.2000);
    Tk('GND', eTopLayer, 0.30, 33.7500, 31.7000, 33.7500, 33.6250);
    Tk('GND', eTopLayer, 0.30, 33.7500, 33.6250, 34.3250, 34.2000);
    Tk('VDD_3V3', eTopLayer, 0.50, 32.6750, 34.2000, 31.4000, 34.2000);
    Tk('GND', eTopLayer, 0.50, 34.3250, 34.2000, 34.3250, 35.5000);
    Tk('BOOT0', eTopLayer, 0.20, 35.2500, 31.7000, 35.2500, 36.5750);
    Tk('GND', eTopLayer, 0.50, 35.2500, 38.2250, 35.2500, 39.5000);
    Tk('I2C1_SDA', eTopLayer, 0.20, 35.7500, 31.7000, 35.7500, 33.0000);
    Tk('I2C1_SDA', eTopLayer, 0.20, 35.7500, 33.0000, 37.2500, 34.5000);
    Tk('I2C1_SDA', eTopLayer, 0.20, 37.2500, 34.5000, 37.2500, 50.0000);
    Tk('I2C1_SDA', eTopLayer, 0.20, 37.2500, 50.0000, 69.6000, 50.0000);
    Tk('I2C1_SDA', eTopLayer, 0.20, 69.6000, 50.0000, 69.6000, 9.9600);
    Tk('I2C1_SDA', eTopLayer, 0.20, 69.6000, 9.9600, 63.0000, 9.9600);
    Tk('I2C1_SCL', eTopLayer, 0.20, 36.2500, 31.7000, 36.2500, 32.9000);
    Tk('I2C1_SCL', eTopLayer, 0.20, 36.2500, 32.9000, 37.8500, 34.5000);
    Tk('I2C1_SCL', eTopLayer, 0.20, 37.8500, 34.5000, 37.8500, 49.4000);
    Tk('I2C1_SCL', eTopLayer, 0.20, 37.8500, 49.4000, 69.0000, 49.4000);
    Tk('I2C1_SCL', eTopLayer, 0.20, 69.0000, 49.4000, 69.0000, 12.5000);
    Tk('I2C1_SCL', eTopLayer, 0.20, 69.0000, 12.5000, 63.0000, 12.5000);
    Tk('I2C1_SCL', eTopLayer, 0.20, 37.8500, 43.0000, 38.6750, 43.0000);
    Tk('VDD_3V3', eTopLayer, 0.50, 40.3250, 43.0000, 41.6000, 43.0000);
    Tk('I2C1_SDA', eTopLayer, 0.20, 37.2500, 43.0000, 36.2250, 43.0000);
    Tk('VDD_3V3', eTopLayer, 0.50, 34.5750, 43.0000, 33.3000, 43.0000);
    Tk('SWCLK', eTopLayer, 0.20, 40.7500, 31.7000, 40.7500, 33.4000);
    Tk('SWCLK', eBottomLayer, 0.20, 40.7500, 33.4000, 40.7500, 44.9600);
    Tk('SWCLK', eBottomLayer, 0.20, 40.7500, 44.9600, 63.0000, 44.9600);
    Tk('SWDIO', eTopLayer, 0.20, 42.7000, 28.7500, 47.6000, 28.7500);
    Tk('SWDIO', eTopLayer, 0.20, 47.6000, 28.7500, 47.6000, 47.5000);
    Tk('SWDIO', eTopLayer, 0.20, 47.6000, 47.5000, 63.0000, 47.5000);
    Tk('VCAP2', eTopLayer, 0.20, 42.7000, 29.2500, 45.4000, 29.2500);
    Tk('VCAP2', eTopLayer, 0.20, 45.4000, 29.2500, 46.2500, 30.1000);
    Tk('VCAP2', eTopLayer, 0.20, 46.2500, 30.1000, 46.2500, 30.9000);
    Tk('GND', eTopLayer, 0.50, 46.2500, 32.9000, 46.2500, 34.2000);
    Tk('VDD_3V3', eTopLayer, 0.30, 42.7000, 29.7500, 44.4000, 29.7500);
    Tk('VDD_3V3', eTopLayer, 0.30, 44.4000, 29.7500, 44.4000, 30.7750);
    Tk('VDD_3V3', eTopLayer, 0.50, 44.4000, 30.7750, 43.1000, 30.7750);
    Tk('GND', eTopLayer, 0.50, 44.4000, 32.4250, 44.4000, 33.7000);
    Tk('VDD_3V3', eTopLayer, 0.50, 43.0000, 38.0000, 43.0000, 39.9000);
    Tk('GND', eTopLayer, 0.50, 46.0000, 38.0000, 46.0000, 39.9000);
    Tk('GND', eTopLayer, 0.30, 33.7500, 20.3000, 33.7500, 19.3000);
    Tk('GND', eTopLayer, 0.30, 33.7500, 19.3000, 33.2000, 18.7500);
    Tk('GND', eTopLayer, 0.30, 33.2000, 18.7500, 32.9000, 18.4500);
    Tk('VDD_3V3', eTopLayer, 0.30, 34.2500, 20.3000, 34.2500, 18.6000);
    Tk('VDD_3V3', eTopLayer, 0.30, 34.2500, 18.6000, 33.6000, 17.9500);
    Tk('VDD_3V3', eTopLayer, 0.30, 33.6000, 17.9500, 33.6000, 17.6000);
    Tk('VDD_3V3', eTopLayer, 0.50, 33.6000, 17.6000, 33.6000, 16.6000);
    Tk('GND', eTopLayer, 0.50, 31.9500, 16.6000, 31.9500, 15.3000);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 34.7500, 20.3000, 34.7500, 12.2000);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 34.7500, 12.2000, 46.0000, 12.2000);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 46.0000, 12.2000, 48.4000, 14.6000);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 48.4000, 14.6000, 66.8000, 14.6000);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 66.8000, 14.6000, 66.8000, 31.0000);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 66.8000, 31.0000, 63.0000, 31.0000);
    Tk('SPI1_SCK', eTopLayer, 0.20, 35.2500, 20.3000, 35.2500, 12.8000);
    Tk('SPI1_SCK', eTopLayer, 0.20, 35.2500, 12.8000, 46.0000, 12.8000);
    Tk('SPI1_SCK', eTopLayer, 0.20, 46.0000, 12.8000, 48.4000, 15.2000);
    Tk('SPI1_SCK', eTopLayer, 0.20, 48.4000, 15.2000, 66.2000, 15.2000);
    Tk('SPI1_SCK', eTopLayer, 0.20, 66.2000, 15.2000, 66.2000, 28.4600);
    Tk('SPI1_SCK', eTopLayer, 0.20, 66.2000, 28.4600, 63.0000, 28.4600);
    Tk('SPI1_MISO', eTopLayer, 0.20, 35.7500, 20.3000, 35.7500, 13.4000);
    Tk('SPI1_MISO', eTopLayer, 0.20, 35.7500, 13.4000, 46.0000, 13.4000);
    Tk('SPI1_MISO', eTopLayer, 0.20, 46.0000, 13.4000, 48.4000, 15.8000);
    Tk('SPI1_MISO', eTopLayer, 0.20, 48.4000, 15.8000, 65.6000, 15.8000);
    Tk('SPI1_MISO', eTopLayer, 0.20, 65.6000, 15.8000, 65.6000, 25.9200);
    Tk('SPI1_MISO', eTopLayer, 0.20, 65.6000, 25.9200, 63.0000, 25.9200);
    Tk('SPI1_MOSI', eTopLayer, 0.20, 36.2500, 20.3000, 36.2500, 14.0000);
    Tk('SPI1_MOSI', eTopLayer, 0.20, 36.2500, 14.0000, 46.0000, 14.0000);
    Tk('SPI1_MOSI', eTopLayer, 0.20, 46.0000, 14.0000, 48.4000, 16.4000);
    Tk('SPI1_MOSI', eTopLayer, 0.20, 48.4000, 16.4000, 65.0000, 16.4000);
    Tk('SPI1_MOSI', eTopLayer, 0.20, 65.0000, 16.4000, 65.0000, 23.3800);
    Tk('SPI1_MOSI', eTopLayer, 0.20, 65.0000, 23.3800, 63.0000, 23.3800);
    Tk('SPI1_CS_N', eTopLayer, 0.20, 44.0000, 12.2000, 44.0000, 11.4250);
    Tk('VDD_3V3', eTopLayer, 0.50, 44.0000, 9.7750, 44.0000, 8.4000);
    Tk('STAT', eTopLayer, 0.20, 37.7500, 20.3000, 37.7500, 18.6000);
    Tk('STAT', eBottomLayer, 0.20, 37.7500, 18.6000, 35.7500, 16.6000);
    Tk('STAT', eBottomLayer, 0.20, 35.7500, 16.6000, 25.6000, 16.6000);
    Tk('STAT', eBottomLayer, 0.20, 25.6000, 16.6000, 23.0000, 14.0000);
    Tk('STAT', eBottomLayer, 0.20, 23.0000, 14.0000, 23.0000, 13.2000);
    Tk('STAT', eTopLayer, 0.20, 23.0000, 13.2000, 23.0000, 11.8250);
    Tk('BOOT1', eTopLayer, 0.20, 38.7500, 20.3000, 38.7500, 18.1250);
    Tk('GND', eTopLayer, 0.50, 38.7500, 16.4750, 38.7500, 15.2000);
    Tk('VCAP1', eTopLayer, 0.20, 40.2500, 20.3000, 40.2500, 18.5000);
    Tk('GND', eTopLayer, 0.50, 40.6500, 16.2000, 40.6500, 15.0000);
    Tk('VDD_3V3', eTopLayer, 0.30, 40.7500, 20.3000, 40.7500, 19.6000);
    Tk('VDD_3V3', eTopLayer, 0.30, 40.7500, 19.6000, 41.4000, 19.6000);
    Tk('VDD_3V3', eTopLayer, 0.30, 41.4000, 19.6000, 42.6000, 18.4000);
    Tk('VDD_3V3', eTopLayer, 0.50, 42.6000, 18.4250, 43.9000, 18.4250);
    Tk('GND', eTopLayer, 0.50, 42.6000, 16.7750, 42.6000, 15.5000);
    Tk('NRST', eBottomLayer, 0.20, 29.9500, 26.4500, 28.7000, 25.2000);
    Tk('NRST', eBottomLayer, 0.20, 28.7000, 25.2000, 17.6000, 25.2000);
    Tk('NRST', eBottomLayer, 0.20, 17.6000, 25.2000, 14.2000, 21.8000);
    Tk('NRST', eBottomLayer, 0.20, 14.2000, 21.8000, 14.2000, 11.8000);
    Tk('NRST', eTopLayer, 0.20, 14.2000, 11.8000, 14.2000, 10.0000);
    Tk('NRST', eTopLayer, 0.20, 14.2000, 10.8250, 16.2000, 10.8250);
    Tk('NRST', eBottomLayer, 0.20, 29.9500, 26.4500, 47.0000, 26.4500);
    Tk('NRST', eBottomLayer, 0.20, 47.0000, 26.4500, 47.0000, 42.4200);
    Tk('NRST', eBottomLayer, 0.20, 47.0000, 42.4200, 63.0000, 42.4200);
    Tk('NRST', eBottomLayer, 0.20, 47.0000, 26.4500, 47.0000, 6.3000);
    Tk('NRST', eTopLayer, 0.20, 47.0000, 6.3000, 47.0000, 4.5000);
    Tk('GND', eTopLayer, 0.50, 10.8000, 10.0000, 10.8000, 11.8000);
    Tk('GND', eTopLayer, 0.50, 16.2000, 9.1750, 16.2000, 7.9000);
    Tk('PWR_A', eTopLayer, 0.20, 19.0000, 10.1750, 19.0000, 8.7500);
    Tk('VDD_3V3', eTopLayer, 0.50, 19.0000, 11.8250, 19.0000, 13.1000);
    Tk('GND', eTopLayer, 0.50, 19.0000, 7.2500, 20.2000, 7.2500);
    Tk('STAT_A', eTopLayer, 0.20, 23.0000, 10.1750, 23.0000, 8.7500);
    Tk('GND', eTopLayer, 0.50, 23.0000, 7.2500, 24.2000, 7.2500);
    Tk('VDD_3V3', eTopLayer, 0.50, 35.0000, 4.5000, 35.0000, 6.3000);
    Tk('GND', eTopLayer, 0.50, 41.0000, 4.5000, 41.0000, 6.3000);
    Vi('GND', 13.3000, 35.9000);
    Vi('GND', 13.3000, 34.1000);
    Vi('VBUS_5V', 8.4000, 36.5200);
    Vi('VBUS_5V', 8.4000, 33.4800);
    Vi('GND', 14.5000, 44.0000);
    Vi('GND', 10.5000, 45.9000);
    Vi('VDD_3V3', 12.2000, 47.2000);
    Vi('GND', 16.9000, 47.2000);
    Vi('GND', 26.5000, 34.3000);
    Vi('GND', 24.7750, 22.0000);
    Vi('GND', 26.5000, 25.9000);
    Vi('GND', 20.9000, 29.7000);
    Vi('NRST', 29.9500, 26.4500);
    Vi('GND', 29.9500, 24.5500);
    Vi('VDD_3V3', 29.4000, 22.4250);
    Vi('GND', 28.4000, 20.5000);
    Vi('GND', 26.6000, 20.3000);
    Vi('VDD_3V3', 31.6000, 31.5750);
    Vi('GND', 30.2500, 34.5000);
    Vi('VDD_3V3', 31.4000, 34.2000);
    Vi('GND', 34.3250, 35.5000);
    Vi('GND', 35.2500, 39.5000);
    Vi('VDD_3V3', 41.6000, 43.0000);
    Vi('VDD_3V3', 33.3000, 43.0000);
    Vi('SWCLK', 40.7500, 33.4000);
    Vi('GND', 46.2500, 34.2000);
    Vi('VDD_3V3', 43.1000, 30.7750);
    Vi('GND', 44.4000, 33.7000);
    Vi('VDD_3V3', 43.0000, 39.9000);
    Vi('GND', 46.0000, 39.9000);
    Vi('GND', 32.9000, 18.4500);
    Vi('VDD_3V3', 33.6000, 17.6000);
    Vi('GND', 31.9500, 15.3000);
    Vi('VDD_3V3', 44.0000, 8.4000);
    Vi('STAT', 37.7500, 18.6000);
    Vi('STAT', 23.0000, 13.2000);
    Vi('GND', 38.7500, 15.2000);
    Vi('GND', 40.6500, 15.0000);
    Vi('VDD_3V3', 43.9000, 18.4250);
    Vi('GND', 42.6000, 15.5000);
    Vi('NRST', 14.2000, 11.8000);
    Vi('NRST', 47.0000, 6.3000);
    Vi('GND', 10.8000, 11.8000);
    Vi('GND', 16.2000, 7.9000);
    Vi('VDD_3V3', 19.0000, 13.1000);
    Vi('GND', 20.2000, 7.2500);
    Vi('GND', 24.2000, 7.2500);
    Vi('VDD_3V3', 35.0000, 6.3000);
    Vi('GND', 41.0000, 6.3000);
  finally
    PCBServer.PostProcess;
  end;
  L('tracks 164 vias 49');
  SaveBoard;
end;

{ generated by silk.py }
procedure ClearFreeSilk;
var It : IPCB_BoardIterator; O : IPCB_Primitive; Lst : TInterfaceList; I : Integer;
begin
  Lst := TInterfaceList.Create;
  It := Board.BoardIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eTextObject, eArcObject, eTrackObject));
  It.AddFilter_LayerSet(MkSet(eTopOverlay, eBottomOverlay));
  It.AddFilter_Method(eProcessAll);
  O := It.FirstPCBObject;
  while O <> nil do begin if not O.InComponent then Lst.Add(O); O := It.NextPCBObject; end;
  Board.BoardIterator_Destroy(It);
  for I := 0 to Lst.Count - 1 do Board.RemovePCBObject(Lst.Items[I]);
  L('cleared free silk ' + IntToStr(Lst.Count));
end;

procedure Tx(S : String; X, Y, H : Double; Lyr : Integer; TTF, Mir : Boolean);
var T : IPCB_Text;
begin
  T := PCBServer.PCBObjectFactory(eTextObject, eNoDimension, eCreate_Default);
  T.Layer := Lyr; T.Text := S; T.Size := MM(H); T.Width := MM(0.15);
  if TTF then begin T.UseTTFonts := True; T.FontName := 'Arial'; T.Bold := True; end else T.UseTTFonts := False;
  T.MirrorFlag := Mir;
  T.XLocation := OX + MM(X); T.YLocation := OY + MM(Y);
  Board.AddPCBObject(T);
end;

procedure Dot(X, Y : Double);
var A : IPCB_Arc;
begin
  A := PCBServer.PCBObjectFactory(eArcObject, eNoDimension, eCreate_Default);
  A.XCenter := OX + MM(X); A.YCenter := OY + MM(Y); A.Radius := MM(0.15); A.LineWidth := MM(0.25);
  A.StartAngle := 0; A.EndAngle := 360; A.Layer := eTopOverlay;
  Board.AddPCBObject(A);
end;

procedure Des(Ref : String; X, Y : Double);
var C : IPCB_Component;
begin
  C := Board.GetPcbComponentByRefDes(Ref);
  if C = nil then begin L('ERROR missing ' + Ref); exit; end;
  C.NameAutoPosition := eAutoPos_Manual;
  C.Name.BeginModify;
  C.Name.Rotation := 0;
  C.Name.MoveToXY(OX + MM(X), OY + MM(Y));
  C.Name.EndModify;
  C.Name.GraphicallyInvalidate;
end;

procedure SilkApply;
begin
  StartLog('SilkApply');
  if not OpenBoard then exit;
  PCBServer.PreProcess;
  try
    ClearFreeSilk;
    Des('C10', 30.900, 35.100);
    Des('C11', 28.683, 34.100);
    Des('R5', 34.583, 39.100);
    Des('C5', 25.834, 33.900);
    Des('R10', 28.101, 27.300);
    Des('C14', 27.700, 20.100);
    Des('C15', 25.401, 24.600);
    Des('C6', 21.983, 21.700);
    Des('C7', 30.808, 14.900);
    Des('R8', 38.083, 14.800);
    Des('C12', 39.950, 14.400);
    Des('C8', 42.434, 15.100);
    Des('C9', 43.733, 33.300);
    Des('C13', 45.250, 29.100);
    Des('C3', 42.133, 35.900);
    Des('Y1', 24.167, 28.100);
    Des('U1', 36.142, 25.600);
    Des('R6', 37.534, 41.300);
    Des('R7', 33.434, 41.300);
    Des('R9', 43.333, 8.100);
    Des('C1', 9.967, 42.500);
    Des('C2', 12.583, 48.300);
    Des('U2', 13.659, 43.600);
    Des('R1', 9.567, 36.800);
    Des('R2', 9.233, 32.400);
    Des('J1', 3.342, 34.600);
    Des('SW1', 8.667, 8.000);
    Des('C4', 15.534, 7.500);
    Des('R3', 18.334, 12.700);
    Des('R4', 22.334, 12.700);
    Des('D1', 19.867, 9.350);
    Des('D2', 23.834, 9.350);
    Des('TP1', 26.767, 5.900);
    Des('TP2', 33.934, 6.000);
    Des('TP3', 39.934, 6.000);
    Des('TP4', 45.934, 6.000);
    Des('J2', 59.811, 49.170);
    Des('J3', 59.944, 32.670);
    Des('J4', 59.877, 14.170);
    Dot(64.800, 47.500);
    Dot(64.800, 31.000);
    Dot(64.800, 12.500);
    Tx('SWDIO', 57.351, 47.100, 0.80, eTopOverlay, False, False);
    Tx('SWCLK', 57.218, 44.560, 0.80, eTopOverlay, False, False);
    Tx('NRST', 58.018, 42.020, 0.80, eTopOverlay, False, False);
    Tx('3V3', 58.817, 39.480, 0.80, eTopOverlay, False, False);
    Tx('GND', 58.817, 36.940, 0.80, eTopOverlay, False, False);
    Tx('CS', 59.617, 30.600, 0.80, eTopOverlay, False, False);
    Tx('SCK', 58.817, 28.060, 0.80, eTopOverlay, False, False);
    Tx('MISO', 58.151, 25.520, 0.80, eTopOverlay, False, False);
    Tx('MOSI', 58.284, 22.980, 0.80, eTopOverlay, False, False);
    Tx('3V3', 58.817, 20.440, 0.80, eTopOverlay, False, False);
    Tx('GND', 58.817, 17.900, 0.80, eTopOverlay, False, False);
    Tx('SCL', 58.817, 12.100, 0.80, eTopOverlay, False, False);
    Tx('SDA', 58.817, 9.560, 0.80, eTopOverlay, False, False);
    Tx('3V3', 58.817, 7.020, 0.80, eTopOverlay, False, False);
    Tx('GND', 58.817, 4.480, 0.80, eTopOverlay, False, False);
    Tx('5V', 28.334, 2.100, 0.80, eTopOverlay, False, False);
    Tx('3V3', 33.934, 2.100, 0.80, eTopOverlay, False, False);
    Tx('GND', 39.934, 2.100, 0.80, eTopOverlay, False, False);
    Tx('NRST', 45.534, 2.100, 0.80, eTopOverlay, False, False);
    Tx('RST', 11.434, 7.400, 0.80, eTopOverlay, False, False);
    Tx('PWR', 17.933, 5.300, 0.80, eTopOverlay, False, False);
    Tx('STAT', 21.534, 5.300, 0.80, eTopOverlay, False, False);
    Tx('5V IN', 1.800, 40.900, 0.80, eTopOverlay, False, False);
    Tx('SWD', 61.744, 49.170, 0.80, eTopOverlay, False, False);
    Tx('SPI', 61.877, 32.670, 0.80, eTopOverlay, False, False);
    Tx('I2C', 61.810, 14.170, 0.80, eTopOverlay, False, False);
    Tx('STM32F405 '#8226' Rev A', 22.163, 48.302, 1.20, eTopOverlay, True, False);
    Tx('Niketh Nallamolu', 30.465, 40.774, 1.00, eBottomOverlay, True, True);
    Tx('STM32F405 Control Board  Rev A', 33.992, 38.968, 1.00, eBottomOverlay, True, True);
  finally
    PCBServer.PostProcess;
  end;
  L('silk applied');
  SaveBoard;
end;
