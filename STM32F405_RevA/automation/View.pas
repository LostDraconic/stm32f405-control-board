procedure ShowSch;
var Doc : IServerDocument;
begin
  Doc := Client.OpenDocument('SCH', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchDoc');
  Client.ShowDocument(Doc);
  ResetParameters;
  AddStringParameter('Action', 'Document');
  RunProcess('Sch:Zoom');
end;

procedure ShowPcb;
var Doc : IServerDocument;
begin
  Doc := Client.OpenDocument('PCB', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  Client.ShowDocument(Doc);
  ResetParameters;
  AddStringParameter('Action', 'Board');
  RunProcess('PCB:Zoom');
end;

procedure SheetInfo;
var Sch : ISch_Document; SL : TStringList;
begin
  SL := TStringList.Create;
  Sch := SchServer.GetCurrentSchDocument;
  SL.Add('sizeX=' + IntToStr(CoordToMils(Sch.SheetSizeX)) + ' sizeY=' + IntToStr(CoordToMils(Sch.SheetSizeY)) + ' margin=' + IntToStr(CoordToMils(Sch.SheetMarginWidth)) + ' style=' + IntToStr(Sch.SheetStyle));
  SL.SaveToFile('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\sheetinfo.txt');
end;

procedure CountSch;
var Sch : ISch_Document; SL : TStringList; It : ISch_Iterator; O : ISch_GraphicalObject; C : ISch_Component; N, NW, NL, NP, NN, NX : Integer;
begin
  SL := TStringList.Create;
  Sch := SchServer.GetCurrentSchDocument;
  N := 0; NW := 0; NL := 0; NP := 0; NN := 0; NX := 0;
  It := Sch.SchIterator_Create;
  It.AddFilter_ObjectSet(MkSet(eSchComponent, eWire, eNetLabel, ePowerObject, eNoERC, eLabel));
  O := It.FirstSchObject;
  while O <> nil do
  begin
    if O.ObjectId = eSchComponent then begin C := O; Inc(N); SL.Add('comp ' + C.Designator.Text + ' at ' + IntToStr(CoordToMils(C.Location.X)) + ',' + IntToStr(CoordToMils(C.Location.Y))); end
    else if O.ObjectId = eWire then Inc(NW)
    else if O.ObjectId = eNetLabel then Inc(NL)
    else if O.ObjectId = ePowerObject then Inc(NP)
    else if O.ObjectId = eNoERC then Inc(NN)
    else Inc(NX);
    O := It.NextSchObject;
  end;
  Sch.SchIterator_Destroy(It);
  SL.Insert(0, 'components=' + IntToStr(N) + ' wires=' + IntToStr(NW) + ' netlabels=' + IntToStr(NL) + ' ports=' + IntToStr(NP) + ' noerc=' + IntToStr(NN) + ' labels=' + IntToStr(NX));
  SL.SaveToFile('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\schcount.txt');
end;

{ close script documents left open in the editor after a runtime error so the next run reads the file from disk }
procedure CloseScripts;
var SD : IServerDocument; N : TStringList; I : Integer; F : String;
begin
  N := TStringList.Create;
  N.CommaText := 'BuildPcb.pas,Netlist.pas,BuildSch.pas,BuildSchLib.pas,BuildPcbLib.pas,Eco.pas,DiagLib.pas,Route.pas,Outputs.pas,Place.pas';
  for I := 0 to N.Count - 1 do
  begin
    F := 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\' + N[I];
    SD := Client.GetDocumentByPath(F);
    if SD <> nil then
    begin
      SD.Modified := False;
      Client.CloseDocument(SD);
    end;
  end;
end;

procedure ShowLayerN(Lyr : Integer);
var Doc : IServerDocument; B : IPCB_Board;
begin
  Doc := Client.OpenDocument('PCB', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  Client.ShowDocument(Doc);
  B := PCBServer.GetCurrentPCBBoard;
  if B = nil then exit;
  B.LayerIsDisplayed[Lyr] := True;
  B.CurrentLayer := Lyr;
  B.ViewManager_FullUpdate;
  ResetParameters;
  AddStringParameter('Action', 'Board');
  RunProcess('PCB:Zoom');
end;

procedure ShowL2; begin ShowLayerN(eInternalPlane1); end;
procedure ShowL3; begin ShowLayerN(eInternalPlane2); end;
procedure ShowTop; begin ShowLayerN(eTopLayer); end;
procedure ShowBot; begin ShowLayerN(eBottomLayer); end;

procedure PcbShot;
var Doc : IServerDocument; B : IPCB_Board;
begin
  Doc := Client.OpenDocument('PCB', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  Client.ShowDocument(Doc);
  ResetParameters;
  AddStringParameter('Scope', 'All');
  RunProcess('PCB:DeSelect');
  ResetParameters;
  AddStringParameter('Action', 'Board');
  RunProcess('PCB:Zoom');
  ResetParameters;
  AddStringParameter('Action', 'Out');
  RunProcess('PCB:Zoom');
end;

procedure SchShot;
var Doc : IServerDocument;
begin
  Doc := Client.OpenDocument('SCH', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchDoc');
  Client.ShowDocument(Doc);
  ResetParameters;
  AddStringParameter('Action', 'Document');
  RunProcess('Sch:Zoom');
end;

procedure PcbFrame;
var Doc : IServerDocument; B : IPCB_Board; X0, Y0 : Integer;
begin
  Doc := Client.OpenDocument('PCB', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  Client.ShowDocument(Doc);
  B := PCBServer.GetCurrentPCBBoard;
  if B = nil then exit;
  X0 := B.XOrigin; Y0 := B.YOrigin;
  B.GraphicalView_ZoomOnRect(X0 - MMsToCoord(2), Y0 - MMsToCoord(2), X0 + MMsToCoord(80), Y0 + MMsToCoord(58.5));
  B.ViewManager_FullUpdate;
end;

procedure Pcb3D;
var Doc : IServerDocument;
begin
  Doc := Client.OpenDocument('PCB', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  Client.ShowDocument(Doc);
  ResetParameters;
  RunProcess('PCB:SwitchTo3D');
  ResetParameters;
  AddStringParameter('Action', 'Board');
  RunProcess('PCB:Zoom');
end;

procedure Pcb3DFlip;
begin
  ResetParameters;
  RunProcess('PCB:FlipBoard');
  ResetParameters;
  AddStringParameter('Action', 'Board');
  RunProcess('PCB:Zoom');
end;

procedure Pcb2D;
begin
  ResetParameters;
  RunProcess('PCB:SwitchTo2D');
end;

procedure SingleToggle;
begin
  ResetParameters;
  AddStringParameter('SingleLayerMode', 'Toggle');
  RunProcess('PCB:SetupPreferences');
end;

procedure CurL(Lyr : Integer);
var B : IPCB_Board;
begin
  B := PCBServer.GetCurrentPCBBoard;
  if B = nil then exit;
  B.CurrentLayer := Lyr;
  B.ViewManager_FullUpdate;
end;

procedure CurL2; begin CurL(eInternalPlane1); end;
procedure CurL3; begin CurL(eInternalPlane2); end;
procedure CurTop; begin CurL(eTopLayer); end;
procedure CurBot; begin CurL(eBottomLayer); end;
