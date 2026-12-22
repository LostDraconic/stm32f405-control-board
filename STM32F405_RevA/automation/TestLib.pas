var SL : TStringList;
const OUTF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\testlib_log.txt';
const TPATH = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\scratch_test.PcbLib';

procedure L(S : String); begin SL.Add(S); SL.SaveToFile(OUTF); end;

function CountBoth(Lib : IPCB_Library; Comp : IPCB_LibComponent) : String;
var GI : IPCB_GroupIterator; BI : IPCB_BoardIterator; O : IPCB_Primitive; A, B : Integer;
begin
  A := 0; B := 0;
  GI := Comp.GroupIterator_Create;
  O := GI.FirstPCBObject;
  while O <> nil do begin Inc(A); O := GI.NextPCBObject; end;
  Comp.GroupIterator_Destroy(GI);
  Lib.CurrentComponent := Comp;
  BI := Lib.Board.BoardIterator_Create;
  BI.AddFilter_ObjectSet(AllObjects);
  BI.AddFilter_LayerSet(AllLayers);
  BI.AddFilter_Method(eProcessAll);
  O := BI.FirstPCBObject;
  while O <> nil do begin Inc(B); O := BI.NextPCBObject; end;
  Lib.Board.BoardIterator_Destroy(BI);
  Result := 'group=' + IntToStr(A) + ' board=' + IntToStr(B) + ' GetPrimitiveCount=' + IntToStr(Comp.GetPrimitiveCount(AllObjects));
end;

function MkPad(X, Y : TCoord) : IPCB_Pad;
begin
  Result := PCBServer.PCBObjectFactory(ePadObject, eNoDimension, eCreate_Default);
  Result.X := X; Result.Y := Y;
  Result.TopXSize := MMsToCoord(1); Result.TopYSize := MMsToCoord(1);
  Result.HoleSize := 0; Result.Layer := eTopLayer; Result.Name := '1';
end;

procedure Step1Create;
var Doc : IServerDocument; Lib : IPCB_Library; A, B : IPCB_LibComponent; P : IPCB_Pad;
begin
  SL := TStringList.Create;
  Doc := CreateNewFreeDocumentFromDocumentKind('PCBLIB');
  Doc.SetFileName(TPATH);
  Client.ShowDocument(Doc);
  Lib := PCBServer.GetCurrentPCBLibrary;
  L('origin ' + IntToStr(Lib.Board.XOrigin) + ',' + IntToStr(Lib.Board.YOrigin));

  A := PCBServer.CreatePCBLibComp; A.Name := 'METHOD_A';
  Lib.RegisterComponent(A);
  PCBServer.PreProcess;
  P := MkPad(Lib.Board.XOrigin, Lib.Board.YOrigin);
  A.AddPCBObject(P);
  PCBServer.SendMessageToRobots(A.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, P.I_ObjectAddress);
  PCBServer.PostProcess;
  L('A ' + CountBoth(Lib, A));

  B := PCBServer.CreatePCBLibComp; B.Name := 'METHOD_B';
  Lib.RegisterComponent(B);
  Lib.CurrentComponent := B;
  PCBServer.PreProcess;
  P := MkPad(Lib.Board.XOrigin, Lib.Board.YOrigin);
  Lib.Board.AddPCBObject(P);
  PCBServer.SendMessageToRobots(Lib.Board.I_ObjectAddress, c_Broadcast, PCBM_BoardRegisteration, P.I_ObjectAddress);
  PCBServer.PostProcess;
  L('B ' + CountBoth(Lib, B));

  Doc.Modified := True;
  L('save ' + BoolToStr(Doc.DoFileSave(''), True) + ' exists=' + BoolToStr(FileExists(TPATH), True));
end;

procedure Step2Reopen;
var Doc : IServerDocument; Lib : IPCB_Library; It : IPCB_LibraryIterator; Comp : IPCB_LibComponent;
begin
  SL := TStringList.Create;
  SL.LoadFromFile(OUTF);
  Doc := Client.GetDocumentByPath(TPATH);
  if Doc <> nil then begin Client.CloseDocument(Doc); L('closed'); end;
  Doc := Client.OpenDocument('PCBLIB', TPATH);
  Client.ShowDocument(Doc);
  Lib := PCBServer.GetCurrentPCBLibrary;
  It := Lib.LibraryIterator_Create;
  It.SetState_FilterAll;
  Comp := It.FirstPCBObject;
  while Comp <> nil do
  begin
    L('reopened ' + Comp.Name + ' ' + CountBoth(Lib, Comp));
    Comp := It.NextPCBObject;
  end;
  Lib.LibraryIterator_Destroy(It);
end;
