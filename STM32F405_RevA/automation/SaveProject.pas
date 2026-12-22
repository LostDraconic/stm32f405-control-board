var LogSL : TStringList;
const LOGF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_save.txt';
const BASE = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

function FindPrj(Name : String) : IProject;
var WS : IWorkspace; I : Integer;
begin
  Result := nil;
  WS := GetWorkspace;
  for I := 0 to WS.DM_ProjectCount - 1 do
    if Pos(Name, WS.DM_Projects(I).DM_ProjectFullPath) > 0 then Result := WS.DM_Projects(I);
end;

procedure MakeDoc(Kind, FName : String; Prj : IProject);
var Doc : IServerDocument; ok : Boolean;
begin
  L('create ' + Kind);
  Doc := CreateNewFreeDocumentFromDocumentKind(Kind);
  if Doc = nil then begin L('  nil'); exit; end;
  L('  new ' + Doc.FileName);
  Doc.SetFileName(BASE + FName);
  ok := Doc.DoFileSave(Kind);
  L('  saved=' + BoolToStr(ok, True) + ' as ' + Doc.FileName);
  Prj.DM_AddSourceDocument(BASE + FName);
  L('  added; prj docs=' + IntToStr(Prj.DM_LogicalDocumentCount));
end;

procedure SaveProject;
var Prj : IProject; PDoc : IServerDocument; ok : Boolean;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now));
  Prj := FindPrj('PCB_Project1');
  if Prj = nil then begin L('no project'); exit; end;
  L('found ' + Prj.DM_ProjectFullPath);
  PDoc := Client.GetDocumentByPath(Prj.DM_ProjectFullPath);
  if PDoc = nil then begin L('no server doc for project'); exit; end;
  PDoc.SetFileName(BASE + 'STM32F405_RevA.PrjPcb');
  ok := PDoc.DoFileSave('PCBPROJECT');
  L('project saved=' + BoolToStr(ok, True) + ' path=' + Prj.DM_ProjectFullPath);
  MakeDoc('SCHLIB', 'STM32F405_RevA.SchLib', Prj);
  MakeDoc('PCBLIB', 'STM32F405_RevA.PcbLib', Prj);
  MakeDoc('SCH', 'STM32F405_RevA.SchDoc', Prj);
  MakeDoc('PCB', 'STM32F405_RevA.PcbDoc', Prj);
  PDoc := Client.GetDocumentByPath(Prj.DM_ProjectFullPath);
  ok := PDoc.DoFileSave('PCBPROJECT');
  L('project resaved=' + BoolToStr(ok, True) + ' path=' + Prj.DM_ProjectFullPath);
  L('done');
end;
