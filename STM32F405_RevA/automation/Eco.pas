procedure RunEco;
var Doc : IServerDocument;
begin
  Doc := Client.OpenDocument('PCB', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  Doc := Client.OpenDocument('SCH', 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchDoc');
  Client.ShowDocument(Doc);
  ResetParameters;
  AddStringParameter('ObjectKind', 'Project');
  AddStringParameter('Action', 'UpdateOther');
  AddStringParameter('Index', '1');
  RunProcess('WorkspaceManager:Compare');
end;
