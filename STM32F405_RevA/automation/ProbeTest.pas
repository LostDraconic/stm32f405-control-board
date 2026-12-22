procedure ProbeTest;
var SL : TStringList;
begin
  SL := TStringList.Create;
  SL.Add('script ran');
  SL.Add('time=' + DateTimeToStr(Now));
  SL.Add('docs open=' + IntToStr(Client.Count));
  SL.SaveToFile('C:\Users\Owner\Downloads\STM32F405_Claude_Kit\STM32F405_RevA\automation\probe_out.txt');
  SL.Free;
end;
