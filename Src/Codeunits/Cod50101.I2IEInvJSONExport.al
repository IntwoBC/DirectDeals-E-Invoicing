codeunit 50151 "I2I E-Inv. JSON Export"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD;

    procedure ExportJSON(DocumentNo: Code[20]; DocumentType: Enum "Sales Document Type")
    var
        TempBlob: Codeunit "Temp Blob";
        JSONBuilder: Codeunit "I2I E-Inv. JSON Builder";
        InStream: InStream;
        OutStream: OutStream;
        FileName: Text;
        JSONText: Text;
    begin
        JSONText := JSONBuilder.BuildJSON(DocumentNo, DocumentType);
        TempBlob.CreateOutStream(OutStream, TextEncoding::UTF8);
        OutStream.WriteText(JSONText);
        TempBlob.CreateInStream(InStream, TextEncoding::UTF8);
        FileName := DocumentNo + '.json';
        DownloadFromStream(InStream, '', '', '', FileName);
    end;
}
