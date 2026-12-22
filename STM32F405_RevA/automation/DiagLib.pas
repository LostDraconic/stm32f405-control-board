var SL : TStringList;
const OUTF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\diag_lib.txt';

procedure DiagLib;
var Lib : IPCB_Library; It : IPCB_LibraryIterator; Comp : IPCB_LibComponent;
    GI : IPCB_GroupIterator; BI : IPCB_BoardIterator; O : IPCB_Primitive; N1, N2 : Integer;
begin
  SL := TStringList.Create;
  Lib := PCBServer.GetCurrentPCBLibrary;
  if Lib = nil then begin SL.Add('nil lib'); SL.SaveToFile(OUTF); exit; end;
  SL.Add('lib ' + Lib.Board.FileName);
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do
  begin
    N1 := 0;
    GI := Comp.GroupIterator_Create;
    O := GI.FirstPCBObject;
    while O <> nil do begin Inc(N1); O := GI.NextPCBObject; end;
    Comp.GroupIterator_Destroy(GI);
    SL.Add(Comp.Name + ' group-unfiltered=' + IntToStr(N1));
    SL.SaveToFile(OUTF);
    Comp := It.NextPCBObject;
  end;
  Lib.LibraryIterator_Destroy(It);
  N2 := 0;
  BI := Lib.Board.BoardIterator_Create;
  BI.AddFilter_ObjectSet(AllObjects);
  BI.AddFilter_LayerSet(AllLayers);
  BI.AddFilter_Method(eProcessAll);
  O := BI.FirstPCBObject;
  while O <> nil do begin Inc(N2); O := BI.NextPCBObject; end;
  Lib.Board.BoardIterator_Destroy(BI);
  SL.Add('board objects (current fp) = ' + IntToStr(N2));
  SL.Add('current = ' + Lib.CurrentComponent.Name);
  SL.SaveToFile(OUTF);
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

{ try three ways of attaching a pad to a new footprint and report which one sticks }
procedure TestPad;
var Lib : IPCB_Library; Fp : IPCB_LibComponent; P : IPCB_Pad; XO, YO : TCoord;
begin
  SL := TStringList.Create;
  Lib := PCBServer.GetCurrentPCBLibrary;
  XO := Lib.Board.XOrigin; YO := Lib.Board.YOrigin;

  Fp := PCBServer.CreatePCBLibComp;
  Fp.Name := 'ZZ_TEST_A';
  Lib.RegisterComponent(Fp);
  PCBServer.PreProcess;
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.X := XO; P.Y := YO; P.TopXSize := MMsToCoord(1); P.TopYSize := MMsToCoord(1);
  P.HoleSize := 0; P.Layer := eTopLayer; P.Name := '1';
  Fp.AddPCBObject(P);
  PCBServer.SendMessageToRobots(Fp.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, P.I_ObjectAddress);
  PCBServer.PostProcess;
  SL.Add('A (Fp.AddPCBObject, PreProcess after Register) count=' + IntToStr(CountGroup(Fp)));
  SL.SaveToFile(OUTF);

  Fp := PCBServer.CreatePCBLibComp;
  Fp.Name := 'ZZ_TEST_B';
  Lib.RegisterComponent(Fp);
  Lib.CurrentComponent := Fp;
  PCBServer.PreProcess;
  P := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  P.X := XO; P.Y := YO; P.TopXSize := MMsToCoord(1); P.TopYSize := MMsToCoord(1);
  P.HoleSize := 0; P.Layer := eTopLayer; P.Name := '1';
  Lib.Board.AddPCBObject(P);
  PCBServer.SendMessageToRobots(Lib.Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, P.I_ObjectAddress);
  PCBServer.PostProcess;
  SL.Add('B (Lib.Board.AddPCBObject after CurrentComponent) count=' + IntToStr(CountGroup(Fp)));
  SL.SaveToFile(OUTF);
end;

{ pad-by-pad readback of the active PcbLib, independent of the build script }
procedure DumpPads;
var Lib : IPCB_Library; It : IPCB_LibraryIterator; Comp : IPCB_LibComponent; GI : IPCB_GroupIterator;
    O : IPCB_Primitive; P : IPCB_Pad; XO, YO : TCoord; NP, NO : Integer; S, FN : String;
begin
  SL := TStringList.Create;
  Lib := PCBServer.GetCurrentPCBLibrary;
  FN := 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\readback_pcblib.txt';
  if Lib = nil then begin SL.Add('nil lib'); SL.SaveToFile(FN); exit; end;
  XO := Lib.Board.XOrigin; YO := Lib.Board.YOrigin;
  SL.Add('LIB ' + Lib.Board.FileName + '  read ' + DateTimeToStr(Now));
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do
  begin
    SL.Add('FOOTPRINT ' + Comp.Name + ' height_mm=' + FormatFloat('0.00', CoordToMMs(Comp.Height)));
    NP := 0; NO := 0;
    GI := Comp.GroupIterator_Create;
    O := GI.FirstPCBObject;
    while O <> nil do
    begin
      Inc(NO);
      if O.ObjectId = ePadObject then
      begin
        P := O;
        Inc(NP);
        S := '  pad ' + P.Name + ' x=' + FormatFloat('0.000', CoordToMMs(P.X - XO)) + ' y=' + FormatFloat('0.000', CoordToMMs(P.Y - YO)) +
             ' sx=' + FormatFloat('0.000', CoordToMMs(P.TopXSize)) + ' sy=' + FormatFloat('0.000', CoordToMMs(P.TopYSize)) +
             ' hole=' + FormatFloat('0.000', CoordToMMs(P.HoleSize)) + ' slotlen=' + FormatFloat('0.000', CoordToMMs(P.HoleWidth)) +
             ' holetype=' + IntToStr(P.HoleType) + ' holerot=' + FloatToStr(P.HoleRotation) + ' layer=' + IntToStr(P.Layer) +
             ' plated=' + BoolToStr(P.Plated, True) + ' shape=' + IntToStr(P.TopShape);
        SL.Add(S);
      end;
      O := GI.NextPCBObject;
    end;
    Comp.GroupIterator_Destroy(GI);
    SL.Add('  pads=' + IntToStr(NP) + ' primitives=' + IntToStr(NO));
    SL.SaveToFile(FN);
    Comp := It.NextPCBObject;
  end;
  Lib.LibraryIterator_Destroy(It);
  SL.SaveToFile(FN);
end;

procedure ReopenAndDump;
var Doc : IServerDocument; F : String;
begin
  F := 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbLib';
  Doc := Client.GetDocumentByPath(F);
  if Doc <> nil then Client.CloseDocument(Doc);
  Doc := Client.OpenDocument('PCBLIB', F);
  Client.ShowDocument(Doc);
  DumpPads;
end;

{ count objects of each footprint by making it current and iterating the library board }
procedure DumpViaBoard;
var Lib : IPCB_Library; It : IPCB_LibraryIterator; Comp : IPCB_LibComponent; Names : TStringList;
    BI : IPCB_BoardIterator; O : IPCB_Primitive; P : IPCB_Pad; XO, YO : TCoord; I, NP, NO : Integer; FN, S : String;
begin
  SL := TStringList.Create; Names := TStringList.Create;
  FN := 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\readback_pcblib.txt';
  Lib := PCBServer.GetCurrentPCBLibrary;
  XO := Lib.Board.XOrigin; YO := Lib.Board.YOrigin;
  SL.Add('LIB ' + Lib.Board.FileName + '  read ' + DateTimeToStr(Now) + '  origin=' + IntToStr(XO) + ',' + IntToStr(YO) + '  (coordinates below are mm relative to library origin)');
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do begin Names.Add(Comp.Name); Comp := It.NextPCBObject; end;
  Lib.LibraryIterator_Destroy(It);
  Names.Sort;
  for I := 0 to Names.Count - 1 do
  begin
    Comp := Lib.GetComponentByName(Names[I]);
    Lib.CurrentComponent := Comp;
    SL.Add('FOOTPRINT ' + Comp.Name + ' height_mm=' + FormatFloat('0.00', CoordToMMs(Comp.Height)));
    SL.Add('  desc: ' + Comp.Description);
    NP := 0; NO := 0;
    BI := Lib.Board.BoardIterator_Create;
    BI.AddFilter_ObjectSet(AllObjects);
    BI.AddFilter_LayerSet(AllLayers);
    BI.AddFilter_Method(eProcessAll);
    O := BI.FirstPCBObject;
    while O <> nil do
    begin
      Inc(NO);
      if O.ObjectId = ePadObject then
      begin
        P := O; Inc(NP);
        S := '  pad ' + P.Name + ' x=' + FormatFloat('0.000', CoordToMMs(P.X - XO)) + ' y=' + FormatFloat('0.000', CoordToMMs(P.Y - YO)) +
             ' sx=' + FormatFloat('0.000', CoordToMMs(P.TopXSize)) + ' sy=' + FormatFloat('0.000', CoordToMMs(P.TopYSize)) +
             ' hole=' + FormatFloat('0.000', CoordToMMs(P.HoleSize)) + ' slotlen=' + FormatFloat('0.000', CoordToMMs(P.HoleWidth)) +
             ' holetype=' + IntToStr(P.HoleType) + ' holerot=' + FloatToStr(P.HoleRotation) + ' layer=' + IntToStr(P.Layer) +
             ' plated=' + BoolToStr(P.Plated, True) + ' shape=' + IntToStr(P.TopShape);
        SL.Add(S);
      end;
      O := BI.NextPCBObject;
    end;
    Lib.Board.BoardIterator_Destroy(BI);
    SL.Add('  pads=' + IntToStr(NP) + ' objects=' + IntToStr(NO));
    SL.SaveToFile(FN);
  end;
  Lib.CurrentComponent := Lib.GetComponentByName('LQFP64_10x10mm_P0.5mm');
  Lib.Board.ViewManager_FullUpdate;
  ResetParameters; AddStringParameter('Action', 'All'); RunProcess('PCB:Zoom');
  SL.SaveToFile(FN);
end;

procedure ReopenScratchDump;
var Doc : IServerDocument; F : String;
begin
  F := 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\scratch_fp.PcbLib';
  Doc := Client.GetDocumentByPath(F);
  if Doc <> nil then Client.CloseDocument(Doc);
  Doc := Client.OpenDocument('PCBLIB', F);
  Client.ShowDocument(Doc);
  DumpViaBoard;
end;
