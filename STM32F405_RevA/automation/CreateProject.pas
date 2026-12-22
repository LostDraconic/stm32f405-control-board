var LogSL : TStringList;
const LOGF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_create.txt';
const BASE = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

procedure CreateProject;
var WS : IWorkspace; Doc : IServerDocument; Prj : IProject; I : Integer;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now));
  WS := GetWorkspace;
  L('projects=' + IntToStr(WS.DM_ProjectCount));
  for I := 0 to WS.DM_ProjectCount - 1 do
    L('  prj ' + IntToStr(I) + ' ' + WS.DM_Projects(I).DM_ProjectFullPath);
  L('step1 create PCBPROJECT');
  Doc := CreateNewDocumentFromDocumentKind('PCBPROJECT');
  if Doc = nil then L('  nil') else L('  ok ' + Doc.FileName);
  L('projects=' + IntToStr(WS.DM_ProjectCount));
  for I := 0 to WS.DM_ProjectCount - 1 do
    L('  prj ' + IntToStr(I) + ' ' + WS.DM_Projects(I).DM_ProjectFullPath);
  Prj := WS.DM_FocusedProject;
  if Prj <> nil then L('focused=' + Prj.DM_ProjectFullPath + ' kind=' + Prj.DM_ObjectKindString);
  L('done');
end;
