{ Outputs for STM32F405 Rev A: uses copies of Altium's shipped OutJob templates. }
const
  BASE = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\';
  PRJ  = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA.PrjPcb';
  FAB  = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA_Fabrication.OutJob';
  ASMJ  = 'C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\STM32F405_RevA_Assembly.OutJob';
var LogSL : TStringList;

procedure L(S : String);
begin
  LogSL.Add(S);
  LogSL.SaveToFile(BASE + 'automation\log_outputs.txt');
end;

procedure StartLog(T : String);
begin
  LogSL := TStringList.Create;
  if FileExists(BASE + 'automation\log_outputs.txt') then LogSL.LoadFromFile(BASE + 'automation\log_outputs.txt');
  L('=== ' + T + ' ' + DateTimeToStr(Now));
end;

function FindPrj : IProject;
var I : Integer;
begin
  Result := nil;
  for I := 0 to GetWorkspace.DM_ProjectCount - 1 do
    if UpperCase(GetWorkspace.DM_Projects(I).DM_ProjectFullPath) = UpperCase(PRJ) then
      Result := GetWorkspace.DM_Projects(I);
end;

function HasDoc(P : IProject; F : String) : Boolean;
var I : Integer;
begin
  Result := False;
  for I := 0 to P.DM_LogicalDocumentCount - 1 do
    if UpperCase(P.DM_LogicalDocuments(I).DM_FullPath) = UpperCase(F) then Result := True;
end;

procedure AddOutJobs;
var P : IProject;
begin
  StartLog('AddOutJobs');
  P := FindPrj;
  if P = nil then begin L('project not found'); exit; end;
  if not HasDoc(P, FAB) then P.DM_AddSourceDocument(FAB);
  if not HasDoc(P, ASMJ) then P.DM_AddSourceDocument(ASMJ);
  L('fab in project=' + BoolToStr(HasDoc(P, FAB), True) + ' asm in project=' + BoolToStr(HasDoc(P, ASMJ), True));
  ResetParameters;
  AddStringParameter('ObjectKind', 'Project');
  AddStringParameter('FileName', PRJ);
  RunProcess('WorkspaceManager:SaveObject');
  L('project saved');
end;

procedure FocusJob(F : String);
var D : IServerDocument;
begin
  D := Client.OpenDocument('OUTPUTJOB', F);
  if D = nil then D := Client.OpenDocument('OutputJob', F);
  if D <> nil then Client.ShowDocument(D);
  L('focus ' + F + ' doc=' + BoolToStr(D <> nil, True));
end;

procedure RunMedium(F, Medium : String);
begin
  FocusJob(F);
  ResetParameters;
  AddStringParameter('Action', 'Run');
  AddStringParameter('ObjectKind', 'OutputBatch');
  AddStringParameter('OutputMedium', Medium);
  RunProcess('WorkspaceManager:GenerateReport');
  L('generated ' + Medium);
end;

procedure PdfMedium(F, Medium : String);
begin
  FocusJob(F);
  ResetParameters;
  AddStringParameter('Action', 'PublishToPDF');
  AddStringParameter('ObjectKind', 'OutputBatch');
  AddStringParameter('OutputMedium', Medium);
  AddStringParameter('DisableDialog', 'True');
  RunProcess('WorkspaceManager:Print');
  L('published ' + Medium);
end;

procedure SchPdf;    begin StartLog('SchPdf');    PdfMedium(ASMJ, 'Documentation'); end;
procedure AsmPdf;    begin StartLog('AsmPdf');    PdfMedium(ASMJ, 'AssemblyDrawing'); end;
procedure BomGen;    begin StartLog('BomGen');    RunMedium(ASMJ, 'BOM'); end;
procedure AsmData;   begin StartLog('AsmData');   RunMedium(ASMJ, 'AssemblyData'); end;
procedure FabPdf;    begin StartLog('FabPdf');    PdfMedium(FAB, 'PDF'); end;
procedure FabFiles;  begin StartLog('FabFiles');  RunMedium(FAB, 'Fabrication'); end;
procedure FabReports; begin StartLog('FabReports'); RunMedium(FAB, 'Reports'); end;

procedure CloseJobs;
var SD : IServerDocument;
begin
  StartLog('CloseJobs');
  SD := Client.GetDocumentByPath(FAB);
  if SD <> nil then begin if SD.Modified then L('fab was modified'); Client.CloseDocument(SD); L('closed fab'); end;
  SD := Client.GetDocumentByPath(ASMJ);
  if SD <> nil then begin if SD.Modified then L('asm was modified'); Client.CloseDocument(SD); L('closed asm'); end;
end;

procedure BomExport;
var P : IProject; Flat : IDocument; I, J : Integer; C : IComponent; SL : TStringList; Row, Pn, Pv : String; Doc : IServerDocument;
begin
  StartLog('BomExport');
  Doc := Client.OpenDocument('SCH', BASE + 'STM32F405_RevA.SchDoc');
  P := FindPrj;
  if P = nil then begin L('project not found'); exit; end;
  P.DM_Compile;
  Flat := P.DM_DocumentFlattened;
  if Flat = nil then begin L('no flattened doc'); exit; end;
  SL := TStringList.Create;
  SL.Add('Designator|LibRef|Comment|Footprint|Description|Params');
  for I := 0 to Flat.DM_ComponentCount - 1 do
  begin
    C := Flat.DM_Components(I);
    Row := C.DM_PhysicalDesignator + '|' + C.DM_LibraryReference + '|' + C.DM_Comment + '|' + C.DM_Footprint + '|' + C.DM_Description + '|';
    for J := 0 to C.DM_ParameterCount - 1 do
    begin
      Pn := C.DM_Parameters(J).DM_Name; Pv := C.DM_Parameters(J).DM_Value;
      Row := Row + Pn + '=' + Pv + ';';
    end;
    SL.Add(Row);
  end;
  SL.SaveToFile(BASE + 'evidence\G14_bom_raw_from_compiled_project.txt');
  L('components=' + IntToStr(Flat.DM_ComponentCount));
  SL.Free;
end;

procedure CloseBoardDocs;
var SD : IServerDocument;
begin
  StartLog('CloseBoardDocs');
  SD := Client.GetDocumentByPath(BASE + 'STM32F405_RevA.PcbDoc');
  if SD <> nil then begin L('pcb modified=' + BoolToStr(SD.Modified, True)); Client.CloseDocument(SD); L('closed pcb'); end;
  SD := Client.GetDocumentByPath(BASE + 'STM32F405_RevA.SchDoc');
  if SD <> nil then begin L('sch modified=' + BoolToStr(SD.Modified, True)); Client.CloseDocument(SD); L('closed sch'); end;
end;

procedure ListOpen;
var I : Integer;
begin
  StartLog('ListOpen');
  for I := 0 to GetWorkspace.DM_ProjectCount - 1 do L('open project ' + GetWorkspace.DM_Projects(I).DM_ProjectFullPath + ' docs=' + IntToStr(GetWorkspace.DM_Projects(I).DM_LogicalDocumentCount));
end;

procedure CheckModified;
var SD : IServerDocument; I : Integer; Nm : String;
begin
  StartLog('CheckModified');
  Nm := 'STM32F405_RevA.PcbDoc'; SD := Client.GetDocumentByPath(BASE + Nm); if SD <> nil then L(Nm + ' open modified=' + BoolToStr(SD.Modified, True)) else L(Nm + ' not open');
  Nm := 'STM32F405_RevA.SchDoc'; SD := Client.GetDocumentByPath(BASE + Nm); if SD <> nil then L(Nm + ' open modified=' + BoolToStr(SD.Modified, True)) else L(Nm + ' not open');
  Nm := 'STM32F405_RevA.SchLib'; SD := Client.GetDocumentByPath(BASE + Nm); if SD <> nil then L(Nm + ' open modified=' + BoolToStr(SD.Modified, True)) else L(Nm + ' not open');
  Nm := 'STM32F405_RevA.PcbLib'; SD := Client.GetDocumentByPath(BASE + Nm); if SD <> nil then L(Nm + ' open modified=' + BoolToStr(SD.Modified, True)) else L(Nm + ' not open');
  Nm := 'STM32F405_RevA_Fabrication.OutJob'; SD := Client.GetDocumentByPath(BASE + Nm); if SD <> nil then L(Nm + ' open modified=' + BoolToStr(SD.Modified, True)) else L(Nm + ' not open');
  Nm := 'STM32F405_RevA_Assembly.OutJob'; SD := Client.GetDocumentByPath(BASE + Nm); if SD <> nil then L(Nm + ' open modified=' + BoolToStr(SD.Modified, True)) else L(Nm + ' not open');
end;
