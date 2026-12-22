var SL : TStringList;
const OUTF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\testsch_log.txt';
const SD = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\scratch\';

procedure L(S : String); begin SL.Add(S); SL.SaveToFile(OUTF); end;
function M(V : Integer) : Integer; begin Result := MilsToCoord(V); end;

procedure CloseScratchPcbLibs;
var D : IServerDocument;
begin
  D := Client.GetDocumentByPath('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\scratch_test.PcbLib');
  if D <> nil then Client.CloseDocument(D);
  D := Client.GetDocumentByPath('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\scratch_fp.PcbLib');
  if D <> nil then Client.CloseDocument(D);
end;

procedure StepA_Lib;
var Doc : IServerDocument; Lib : ISch_Lib; Comp : ISch_Component; P : ISch_Pin; R : ISch_Rectangle;
begin
  SL := TStringList.Create;
  CloseScratchPcbLibs;
  Doc := CreateNewFreeDocumentFromDocumentKind('SCHLIB');
  Doc.SetFileName(SD + 'pintest.SchLib');
  Client.ShowDocument(Doc);
  Lib := SchServer.GetCurrentSchDocument;
  L('lib objid=' + IntToStr(Lib.ObjectId));
  Comp := SchServer.SchObjectFactory(eSchComponent, eCreate_Default);
  Comp.CurrentPartID := 1;
  Comp.DisplayMode := 0;
  Comp.LibReference := 'ZZPIN';
  Comp.Designator.Text := 'X?';
  R := SchServer.SchObjectFactory(eRectangle, eCreate_Default);
  R.Location := Point(M(-300), M(-700)); R.Corner := Point(M(0), M(100));
  R.OwnerPartId := 1; R.OwnerPartDisplayMode := 0;
  Comp.AddSchObject(R);
  P := SchServer.SchObjectFactory(ePin, eCreate_Default);
  P.Location := Point(M(0), M(0)); P.Orientation := eRotate0; P.PinLength := M(200);
  P.Designator := '1'; P.Name := 'RIGHT'; P.Electrical := eElectricPassive;
  P.OwnerPartId := 1; P.OwnerPartDisplayMode := 0;
  Comp.AddSchObject(P);
  P := SchServer.SchObjectFactory(ePin, eCreate_Default);
  P.Location := Point(M(-300), M(-500)); P.Orientation := eRotate180; P.PinLength := M(200);
  P.Designator := '2'; P.Name := 'LEFT'; P.Electrical := eElectricPassive;
  P.OwnerPartId := 1; P.OwnerPartDisplayMode := 0;
  Comp.AddSchObject(P);
  Lib.AddSchComponent(Comp);
  SchServer.RobotManager.SendMessage(nil, c_BroadCast, SCHM_PrimitiveRegistration, Comp.I_ObjectAddress);
  Lib.CurrentSchComponent := Comp;
  Lib.GraphicallyInvalidate;
  Doc.Modified := True;
  L('save lib ' + BoolToStr(Doc.DoFileSave(''), True) + ' exists=' + BoolToStr(FileExists(SD + 'pintest.SchLib'), True));
end;

procedure Wire(Sch : ISch_Document; X1, Y1, X2, Y2 : Integer);
var W : ISch_Wire;
begin
  W := SchServer.SchObjectFactory(eWire, eCreate_GlobalCopy);
  W.Location := Point(M(X1), M(Y1));
  W.InsertVertex := 1; W.SetState_Vertex(1, Point(M(X1), M(Y1)));
  W.InsertVertex := 2; W.SetState_Vertex(2, Point(M(X2), M(Y2)));
  W.LineWidth := eSmall;
  Sch.RegisterSchObjectInContainer(W);
end;

procedure NetLbl(Sch : ISch_Document; X, Y : Integer; T : String);
var N : ISch_NetLabel;
begin
  N := SchServer.SchObjectFactory(eNetLabel, eCreate_GlobalCopy);
  N.Location := Point(M(X), M(Y));
  N.Text := T;
  Sch.RegisterSchObjectInContainer(N);
end;

procedure StepB_Sch;
var PDoc, SDoc : IServerDocument; Prj : IProject; Sch : ISch_Document; Comp : ISch_Component;
    It : ISch_Iterator; O : ISch_GraphicalObject; P : ISch_Pin;
begin
  SL := TStringList.Create; SL.LoadFromFile(OUTF);
  PDoc := CreateNewDocumentFromDocumentKind('PCBPROJECT');
  L('project created');
  Prj := GetWorkspace.DM_FocusedProject;
  L('focused project ' + Prj.DM_ProjectFullPath);
  SDoc := CreateNewDocumentFromDocumentKind('SCH');
  SDoc.SetFileName(SD + 'pintest.SchDoc');
  Client.ShowDocument(SDoc);
  Sch := SchServer.GetCurrentSchDocument;
  L('sch objid=' + IntToStr(Sch.ObjectId));
  Comp := nil;
  Sch.PlaceSchComponent(SD + 'pintest.SchLib', 'ZZPIN', Comp);
  if Comp = nil then begin L('PlaceSchComponent returned nil'); exit; end;
  L('placed ' + Comp.LibReference + ' at ' + IntToStr(CoordToMils(Comp.Location.X)) + ',' + IntToStr(CoordToMils(Comp.Location.Y)));
  Comp.MoveToXY(M(2000), M(2000));
  Comp.Designator.Text := 'X1';
  L('moved to ' + IntToStr(CoordToMils(Comp.Location.X)) + ',' + IntToStr(CoordToMils(Comp.Location.Y)));
  It := Comp.SchIterator_Create;
  It.AddFilter_ObjectSet(MkSet(ePin));
  O := It.FirstSchObject;
  while O <> nil do
  begin
    P := O;
    L('pin ' + P.Designator + ' loc=' + IntToStr(CoordToMils(P.Location.X)) + ',' + IntToStr(CoordToMils(P.Location.Y)) + ' orient=' + IntToStr(P.Orientation) + ' len=' + IntToStr(CoordToMils(P.PinLength)));
    O := It.NextSchObject;
  end;
  Comp.SchIterator_Destroy(It);
  { pin 1: location (2000,2000), pointing right, length 200 -> far end (2200,2000)
    pin 2: location (1700,1500), pointing left, length 200 -> far end (1500,1500) }
  Wire(Sch, 2000, 2000, 2000, 2600); NetLbl(Sch, 2000, 2400, 'P1_AT_LOCATION');
  Wire(Sch, 2200, 2000, 2700, 2000); NetLbl(Sch, 2400, 2000, 'P1_AT_FAR_END');
  Wire(Sch, 1700, 1500, 1700, 900);  NetLbl(Sch, 1700, 1100, 'P2_AT_LOCATION');
  Wire(Sch, 1500, 1500, 1000, 1500); NetLbl(Sch, 1200, 1500, 'P2_AT_FAR_END');
  Sch.GraphicallyInvalidate;
  SDoc.Modified := True;
  L('save sch ' + BoolToStr(SDoc.DoFileSave(''), True));
  Prj.DM_AddSourceDocument(SD + 'pintest.SchDoc');
  L('added to project');
end;

procedure StepC_Compile;
var Prj : IProject; Flat : IDocument; I, J : Integer; Net : INet; Pin : IPin; S : String;
begin
  SL := TStringList.Create; SL.LoadFromFile(OUTF);
  Prj := nil;
  for I := 0 to GetWorkspace.DM_ProjectCount - 1 do
  begin
    L('project ' + IntToStr(I) + ' ' + GetWorkspace.DM_Projects(I).DM_ProjectFullPath + ' docs=' + IntToStr(GetWorkspace.DM_Projects(I).DM_LogicalDocumentCount));
    if Pos('PCB_Project', GetWorkspace.DM_Projects(I).DM_ProjectFullPath) > 0 then Prj := GetWorkspace.DM_Projects(I);
  end;
  if Prj = nil then begin L('scratch project not found'); exit; end;
  if Prj.DM_LogicalDocumentCount = 0 then Prj.DM_AddSourceDocument(SD + 'pintest.SchDoc');
  L('compile ' + Prj.DM_ProjectFullPath + ' docs=' + IntToStr(Prj.DM_LogicalDocumentCount));
  Prj.DM_Compile;
  Flat := Prj.DM_DocumentFlattened;
  if Flat = nil then begin L('no flattened doc'); exit; end;
  L('nets=' + IntToStr(Flat.DM_NetCount));
  for I := 0 to Flat.DM_NetCount - 1 do
  begin
    Net := Flat.DM_Nets(I);
    S := 'net ' + Net.DM_NetName + ':';
    for J := 0 to Net.DM_PinCount - 1 do
    begin
      Pin := Net.DM_Pins(J);
      S := S + ' ' + Pin.DM_LogicalPartDesignator + '.' + Pin.DM_PinNumber;
    end;
    L(S);
  end;
end;
