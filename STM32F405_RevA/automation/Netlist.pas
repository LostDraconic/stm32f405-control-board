{ Compile the Rev A project, write the compiled connectivity and the compiler/ERC
  messages, and generate the native Protel netlist. }
var LogSL : TStringList;
const
  LOGF   = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\log_netlist.txt';
  PRJ    = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PrjPcb';
  SCHDOC = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchDoc';
  EVD    = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\evidence\';

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(LOGF);
end;

function FindPrj : IProject;
var I : Integer;
begin
  Result := nil;
  for I := 0 to GetWorkspace.DM_ProjectCount - 1 do
    if UpperCase(GetWorkspace.DM_Projects(I).DM_ProjectFullPath) = UpperCase(PRJ) then
      Result := GetWorkspace.DM_Projects(I);
end;

procedure CompileReport;
var Prj : IProject; Flat : IDocument; I, J : Integer; Net : INet; Pin : INetItem; Part : IPart;
    CSV, Msg, Unc : TStringList; V : IViolation; Lvl : String; Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  L('start ' + DateTimeToStr(Now));
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  Prj := FindPrj;
  if Prj = nil then begin L('project not found'); exit; end;
  L('focused=' + GetWorkspace.DM_FocusedProject.DM_ProjectFullPath);
  Prj.DM_Compile;
  Flat := Prj.DM_DocumentFlattened;
  if Flat = nil then begin L('no flattened document'); exit; end;
  L('parts=' + IntToStr(Flat.DM_PartCount) + ' nets=' + IntToStr(Flat.DM_NetCount));

  CSV := TStringList.Create;
  CSV.Add('Ref,Pin,Net');
  for I := 0 to Flat.DM_NetCount - 1 do
  begin
    Net := Flat.DM_Nets(I);
    for J := 0 to Net.DM_PinCount - 1 do
    begin
      Pin := Net.DM_Pins(J);
      CSV.Add(Pin.DM_LogicalPartDesignator + ',' + Pin.DM_PinNumber + ',' + Net.DM_NetName);
    end;
  end;
  CSV.SaveToFile(EVD + 'G07_compiled_connectivity_from_Altium_DM.csv');
  L('csv rows=' + IntToStr(CSV.Count - 1));

  Unc := TStringList.Create;
  Unc.Add('Ref,Pin,PinName');
  for I := 0 to Flat.DM_PartCount - 1 do
  begin
    Part := Flat.DM_Parts(I);
    for J := 0 to Part.DM_PinCount - 1 do
    begin
      Pin := Part.DM_Pins(J);
      if Pin.DM_FlattenedNetName = '' then
        Unc.Add(Part.DM_LogicalDesignator + ',' + Pin.DM_PinNumber + ',' + Pin.DM_PinName);
    end;
  end;
  Unc.SaveToFile(EVD + 'G07_pins_without_net.csv');
  L('pins without net=' + IntToStr(Unc.Count - 1));

  Msg := TStringList.Create;
  Msg.Add('Level,Descriptor,Detail');
  for I := 0 to Prj.DM_ViolationCount - 1 do
  begin
    V := Prj.DM_Violations(I);
    Lvl := IntToStr(V.DM_ErrorLevel);
    Msg.Add(Lvl + ',"' + V.DM_DescriptorString + '","' + V.DM_DetailString + '"');
  end;
  Msg.SaveToFile(EVD + 'G06_compile_violations.csv');
  L('violations=' + IntToStr(Prj.DM_ViolationCount) + ' outputpath=' + Prj.DM_GetOutputPath);
  L('done');
end;

procedure GenNetlist(Idx : String);
var Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  L('netlist index ' + Idx + ' focused=' + GetWorkspace.DM_FocusedProject.DM_ProjectFullPath);
  ResetParameters;
  AddStringParameter('ObjectKind', 'Netlist');
  AddStringParameter('Index', Idx);
  RunProcess('WorkspaceManager:GenerateReport');
  L('netlist index ' + Idx + ' returned');
end;

procedure Net1; begin GenNetlist('1'); end;
procedure Net2; begin GenNetlist('2'); end;
procedure Net3; begin GenNetlist('3'); end;
procedure Net4; begin GenNetlist('4'); end;
procedure Net5; begin GenNetlist('5'); end;
procedure Net6; begin GenNetlist('6'); end;
procedure Net7; begin GenNetlist('7'); end;

procedure ProjDocs;
var Prj : IProject; I : Integer; D : IDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Prj := FindPrj;
  L('logical docs=' + IntToStr(Prj.DM_LogicalDocumentCount) + ' physical=' + IntToStr(Prj.DM_PhysicalDocumentCount));
  for I := 0 to Prj.DM_LogicalDocumentCount - 1 do
  begin
    D := Prj.DM_LogicalDocuments(I);
    L('  doc ' + D.DM_FullPath + ' kind=' + D.DM_DocumentKind + ' parts=' + IntToStr(D.DM_PartCount) + ' nets=' + IntToStr(D.DM_NetCount));
  end;
  Prj.DM_Compile;
  for I := 0 to Prj.DM_LogicalDocumentCount - 1 do
  begin
    D := Prj.DM_LogicalDocuments(I);
    L('  after compile ' + D.DM_FileName + ' parts=' + IntToStr(D.DM_PartCount) + ' nets=' + IntToStr(D.DM_NetCount));
  end;
  L('flattened parts=' + IntToStr(Prj.DM_DocumentFlattened.DM_PartCount));
end;

procedure GuiCompile;
var Prj : IProject; I : Integer; D : IDocument; Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  ResetParameters;
  AddStringParameter('Action', 'Compile');
  AddStringParameter('ObjectKind', 'Project');
  RunProcess('WorkspaceManager:Compile');
  Prj := FindPrj;
  for I := 0 to Prj.DM_LogicalDocumentCount - 1 do
  begin
    D := Prj.DM_LogicalDocuments(I);
    L('  gui compile ' + D.DM_FileName + ' parts=' + IntToStr(D.DM_PartCount) + ' nets=' + IntToStr(D.DM_NetCount));
  end;
  L('flattened parts=' + IntToStr(Prj.DM_DocumentFlattened.DM_PartCount) + ' nets=' + IntToStr(Prj.DM_DocumentFlattened.DM_NetCount) + ' violations=' + IntToStr(Prj.DM_ViolationCount));
end;

procedure ModState;
var I : Integer; Prj : IProject; D : IDocument; SD : IServerDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Prj := FindPrj;
  for I := 0 to Prj.DM_LogicalDocumentCount - 1 do
  begin
    D := Prj.DM_LogicalDocuments(I);
    SD := Client.GetDocumentByPath(D.DM_FullPath);
    if SD = nil then L('  ' + D.DM_FileName + ' not open')
    else L('  ' + D.DM_FileName + ' open modified=' + BoolToStr(SD.Modified, True) + ' kind=' + SD.Kind);
  end;

end;

procedure Diag2;
var Prj : IProject; T : IDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Prj := FindPrj;

  T := Prj.DM_TopLevelLogicalDocument;
  if T = nil then L('top level logical = nil') else L('top level logical = ' + T.DM_FileName + ' comps=' + IntToStr(T.DM_ComponentCount) + ' parts=' + IntToStr(T.DM_PartCount));
  Prj.DM_SetAsCurrentProject;
  Prj.DM_Compile;
  T := Prj.DM_TopLevelLogicalDocument;
  if T = nil then L('after: top level logical = nil') else L('after: top level = ' + T.DM_FileName + ' comps=' + IntToStr(T.DM_ComponentCount) + ' parts=' + IntToStr(T.DM_PartCount) + ' nets=' + IntToStr(T.DM_NetCount));
  L('flattened parts=' + IntToStr(Prj.DM_DocumentFlattened.DM_PartCount) + ' nets=' + IntToStr(Prj.DM_DocumentFlattened.DM_NetCount));
end;

procedure CloseIfOpen(F : String);
var SD : IServerDocument;
begin
  SD := Client.GetDocumentByPath(F);
  if SD <> nil then
  begin
    if SD.Modified then L('  saving ' + F + ' ' + BoolToStr(SD.DoFileSave(''), True));
    Client.CloseDocument(SD);
    L('  closed ' + F);
  end;
end;

procedure ReopenProject;
var Prj : IProject; B : String; I : Integer; D : IDocument; Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  L('reopen project ' + DateTimeToStr(Now));
  B := 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';
  CloseIfOpen(B + 'STM32F405_RevA.SchDoc');
  CloseIfOpen(B + 'STM32F405_RevA.PcbDoc');
  CloseIfOpen(B + 'STM32F405_RevA.SchLib');
  CloseIfOpen(B + 'STM32F405_RevA.PcbLib');
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  L('  focused before close=' + GetWorkspace.DM_FocusedProject.DM_ProjectFullPath);
  ResetParameters;
  AddStringParameter('ObjectKind', 'FocusedProjectAndDocuments');
  RunProcess('WorkspaceManager:CloseObject');
  if FindPrj = nil then L('  project closed') else L('  project still open');
  ResetParameters;
  AddStringParameter('ObjectKind', 'Project');
  AddStringParameter('FileName', PRJ);
  RunProcess('WorkspaceManager:OpenObject');
  Prj := FindPrj;
  if Prj = nil then begin L('  project not reopened'); exit; end;
  L('  project reopened, logical docs=' + IntToStr(Prj.DM_LogicalDocumentCount));
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  Prj.DM_Compile;
  for I := 0 to Prj.DM_LogicalDocumentCount - 1 do
  begin
    D := Prj.DM_LogicalDocuments(I);
    L('  ' + D.DM_FileName + ' parts=' + IntToStr(D.DM_PartCount) + ' nets=' + IntToStr(D.DM_NetCount));
  end;
  L('  flattened parts=' + IntToStr(Prj.DM_DocumentFlattened.DM_PartCount) + ' nets=' + IntToStr(Prj.DM_DocumentFlattened.DM_NetCount));
end;

procedure ListPrj;
var I : Integer;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  for I := 0 to GetWorkspace.DM_ProjectCount - 1 do L('  open project ' + GetWorkspace.DM_Projects(I).DM_ProjectFullPath);
end;

procedure Net8; begin GenNetlist('8'); end;
procedure Net9; begin GenNetlist('9'); end;
procedure Net10; begin GenNetlist('10'); end;
procedure Net11; begin GenNetlist('11'); end;
procedure Net12; begin GenNetlist('12'); end;
procedure Net13; begin GenNetlist('13'); end;
procedure Net14; begin GenNetlist('14'); end;
procedure Net15; begin GenNetlist('15'); end;
procedure Net16; begin GenNetlist('16'); end;
procedure Net17; begin GenNetlist('17'); end;
procedure Net18; begin GenNetlist('18'); end;
procedure Net19; begin GenNetlist('19'); end;
procedure Net20; begin GenNetlist('20'); end;
procedure Net21; begin GenNetlist('21'); end;
procedure Net22; begin GenNetlist('22'); end;
procedure Net23; begin GenNetlist('23'); end;
procedure Net24; begin GenNetlist('24'); end;
procedure Net25; begin GenNetlist('25'); end;
procedure Net26; begin GenNetlist('26'); end;
procedure Net27; begin GenNetlist('27'); end;
procedure Net28; begin GenNetlist('28'); end;
procedure Net29; begin GenNetlist('29'); end;
procedure Net30; begin GenNetlist('30'); end;

procedure CloseProjectOnly;
var Doc : IServerDocument;
begin
  LogSL := TStringList.Create;
  LogSL.LoadFromFile(LOGF);
  Doc := Client.OpenDocument('SCH', SCHDOC);
  Client.ShowDocument(Doc);
  L('close project; focused=' + GetWorkspace.DM_FocusedProject.DM_ProjectFullPath);
  CloseIfOpen('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchDoc');
  CloseIfOpen('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbDoc');
  CloseIfOpen('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.SchLib');
  CloseIfOpen('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PcbLib');
  if Client.GetDocumentByPath(SCHDOC) = nil then L('  schdoc unloaded') else L('  schdoc still loaded');
  ResetParameters;
  AddStringParameter('ObjectKind', 'FocusedProjectAndDocuments');
  RunProcess('WorkspaceManager:CloseObject');
  if FindPrj = nil then L('  project closed') else L('  project still open');
end;
