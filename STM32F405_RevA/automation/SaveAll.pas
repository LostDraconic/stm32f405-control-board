var LogSL : TStringList;
const LOGF = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_saveall.txt';
const BASE = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

procedure SaveOne(FName : String);
var Doc : IServerDocument; ok : Boolean;
begin
  Doc := Client.GetDocumentByPath(BASE + FName);
  if Doc = nil then begin L(FName + ': not open'); exit; end;
  L(FName + ': kind=' + Doc.Kind + ' modified=' + BoolToStr(Doc.Modified, True));
  Doc.Modified := True;
  ok := Doc.DoFileSave('');
  L('  DoFileSave('''')=' + BoolToStr(ok, True) + ' exists=' + BoolToStr(FileExists(BASE + FName), True));
  if not FileExists(BASE + FName) then
  begin
    ResetParameters;
    AddStringParameter('ObjectKind', 'Document');
    AddStringParameter('FileName', BASE + FName);
    RunProcess('WorkspaceManager:SaveObject');
    L('  SaveObject exists=' + BoolToStr(FileExists(BASE + FName), True));
  end;
end;

procedure SaveAll;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now));
  SaveOne('STM32F405_RevA.SchDoc');
  SaveOne('STM32F405_RevA.PcbDoc');
  SaveOne('STM32F405_RevA.SchLib');
  SaveOne('STM32F405_RevA.PcbLib');
  L('done');
end;
