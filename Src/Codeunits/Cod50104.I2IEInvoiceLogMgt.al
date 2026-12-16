codeunit 50104 "I2I E-Invoice Log Mgt."
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD, tabledata "I2I E-Invoice Log Entry" = RIM;

    procedure StartEntry(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]): Integer
    var
        LastEntry: Record "I2I E-Invoice Log Entry";
        NewEntry: Record "I2I E-Invoice Log Entry";
        IsTechnicalRetry: Boolean;
    begin
        LastEntry.SetRange("I2I Document Type", DocumentType);
        LastEntry.SetRange("I2I Document No.", DocumentNo);
        // preview entries are not send attempts: they must not hide a pending technical retry
        LastEntry.SetFilter("I2I Event Type", '<>%1', LastEntry."I2I Event Type"::Preview);
        if LastEntry.FindLast() then
            IsTechnicalRetry := LastEntry."I2I Status" = LastEntry."I2I Status"::"In Progress";

        NewEntry.Init();
        NewEntry."I2I Document Type" := DocumentType;
        NewEntry."I2I Document No." := DocumentNo;
        NewEntry."I2I Event Type" := NewEntry."I2I Event Type"::Created;
        NewEntry."I2I Status" := NewEntry."I2I Status"::"In Progress";
        if IsTechnicalRetry then begin
            NewEntry."I2I Client Transmission ID" := LastEntry."I2I Client Transmission ID";
            NewEntry."I2I Attempt Count" := LastEntry."I2I Attempt Count" + 1;
        end else
            NewEntry."I2I Attempt Count" := 1;
        NewEntry.Insert(true);

        if not IsTechnicalRetry then begin
            NewEntry."I2I Client Transmission ID" := CopyStr(DocumentNo + '-' + Format(NewEntry."I2I Entry No."), 1, MaxStrLen(NewEntry."I2I Client Transmission ID"));
            NewEntry.Modify();
        end;
        exit(NewEntry."I2I Entry No.");
    end;

    procedure UpdateEntry(EntryNo: Integer; EventType: Enum "I2I E-Invoice Event Type"; Status: Enum "I2I E-Invoice Status"; HTTPStatusCode: Integer; TransmissionID: Text; MessageText: Text; RequestPayload: Text; ResponsePayload: Text)
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        OutStr: OutStream;
    begin
        LogEntry.Get(EntryNo);
        LogEntry."I2I Event Type" := EventType;
        LogEntry."I2I Status" := Status;
        if HTTPStatusCode <> 0 then
            LogEntry."I2I HTTP Status Code" := HTTPStatusCode;
        if TransmissionID <> '' then
            LogEntry."I2I Transmission ID" := CopyStr(TransmissionID, 1, MaxStrLen(LogEntry."I2I Transmission ID"));
        LogEntry."I2I Message" := CopyStr(MessageText, 1, MaxStrLen(LogEntry."I2I Message"));
        if RequestPayload <> '' then begin
            LogEntry."I2I Request Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
            OutStr.WriteText(RequestPayload);
        end;
        if ResponsePayload <> '' then begin
            LogEntry."I2I Response Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
            OutStr.WriteText(ResponsePayload);
        end;
        LogEntry.Modify(true);
    end;

    procedure HasTechnicalRetriesRemaining(EntryNo: Integer): Boolean
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        Setup: Record "I2I E-Invoice Setup";
    begin
        if not Setup.Get() then
            exit(false);
        LogEntry.Get(EntryNo);
        exit(LogEntry."I2I Attempt Count" <= Setup."I2I Max Technical Retries");
    end;

    procedure CanSendAgain(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; var BlockReason: Text): Boolean
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        ReportEntry: Record "I2I E-Invoice Log Entry";
        LatestEntryNo: Integer;
        TransmissionID: Text[100];
        ClientTransmissionID: Text[100];
        HasTransmissionEntry: Boolean;
    begin
        BlockReason := '';
        LogEntry.SetCurrentKey("I2I Entry No.");
        LogEntry.SetRange("I2I Document Type", DocumentType);
        LogEntry.SetRange("I2I Document No.", DocumentNo);
        if LogEntry.FindSet(false) then
            repeat
                if (LogEntry."I2I Transmission ID" <> '') or (LogEntry."I2I Event Type" = LogEntry."I2I Event Type"::Duplicate) then begin
                    LatestEntryNo := LogEntry."I2I Entry No.";
                    TransmissionID := LogEntry."I2I Transmission ID";
                    ClientTransmissionID := LogEntry."I2I Client Transmission ID";
                    HasTransmissionEntry := true;
                end;
            until LogEntry.Next() = 0;

        if not HasTransmissionEntry then
            exit(true);

        LogEntry.Get(LatestEntryNo);
        if LogEntry."I2I Event Type" in [LogEntry."I2I Event Type"::"Report Received", LogEntry."I2I Event Type"::"Report Acknowledged"] then
            case LogEntry."I2I Status" of
                LogEntry."I2I Status"::Processed:
                    begin
                        BlockReason := StrSubstNo(AlreadyDeliveredMsg, TransmissionID);
                        exit(false);
                    end;
                LogEntry."I2I Status"::Failed:
                    exit(true);
                else begin
                    BlockReason := StrSubstNo(OutcomeUnknownMsg, TransmissionID);
                    exit(false);
                end;
            end;

        ReportEntry.SetCurrentKey("I2I Entry No.");
        ReportEntry.SetRange("I2I Document Type", DocumentType);
        ReportEntry.SetRange("I2I Document No.", DocumentNo);
        ReportEntry.SetRange("I2I Event Type", ReportEntry."I2I Event Type"::"Report Received");
        ReportEntry.SetFilter("I2I Entry No.", '>%1', LatestEntryNo);
        if ClientTransmissionID <> '' then
            ReportEntry.SetRange("I2I Client Transmission ID", ClientTransmissionID);
        if TransmissionID <> '' then
            ReportEntry.SetRange("I2I Transmission ID", TransmissionID);

        if not ReportEntry.FindLast() then begin
            BlockReason := StrSubstNo(WaitingForReportMsg, TransmissionID);
            exit(false);
        end;

        case ReportEntry."I2I Status" of
            ReportEntry."I2I Status"::Processed:
                begin
                    BlockReason := StrSubstNo(AlreadyDeliveredMsg, TransmissionID);
                    exit(false);
                end;
            ReportEntry."I2I Status"::Failed:
                exit(true);
            else begin
                BlockReason := StrSubstNo(OutcomeUnknownMsg, TransmissionID);
                exit(false);
            end;
        end;
    end;

    procedure ResetDocumentForRetry(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20])
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        ResetEntry: Record "I2I E-Invoice Log Entry";
    begin
        LogEntry.SetRange("I2I Document Type", DocumentType);
        LogEntry.SetRange("I2I Document No.", DocumentNo);
        LogEntry.SetFilter("I2I Event Type", '<>%1', LogEntry."I2I Event Type"::Preview);
        if LogEntry.FindLast() and (LogEntry."I2I Status" = LogEntry."I2I Status"::"In Progress") then begin
            LogEntry."I2I Event Type" := LogEntry."I2I Event Type"::"Technical Error";
            LogEntry."I2I Status" := LogEntry."I2I Status"::Error;
            LogEntry."I2I Message" := ResetInProgressMsg;
            LogEntry.Modify(true);
        end;

        ResetEntry.Init();
        ResetEntry."I2I Document Type" := DocumentType;
        ResetEntry."I2I Document No." := DocumentNo;
        ResetEntry."I2I Event Type" := ResetEntry."I2I Event Type"::Reset;
        ResetEntry."I2I Status" := ResetEntry."I2I Status"::Open;
        ResetEntry."I2I Message" := ResetForRetryMsg;
        ResetEntry.Insert(true);
    end;

    procedure InsertPreviewEntry(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; PayloadText: Text; MessageText: Text): Integer
    var
        PreviewEntry: Record "I2I E-Invoice Log Entry";
        OutStr: OutStream;
    begin
        // status stays blank and no transmission IDs are set: a preview is never a send attempt.
        // One Preview entry per document: an existing one is updated, otherwise one is created.
        PreviewEntry.SetCurrentKey("I2I Document Type", "I2I Document No.");
        PreviewEntry.SetRange("I2I Document Type", DocumentType);
        PreviewEntry.SetRange("I2I Document No.", DocumentNo);
        PreviewEntry.SetRange("I2I Event Type", PreviewEntry."I2I Event Type"::Preview);
        if PreviewEntry.FindLast() then begin
            PreviewEntry."I2I Entry Date Time" := CurrentDateTime();
            PreviewEntry."I2I UserID" := CopyStr(UserId(), 1, MaxStrLen(PreviewEntry."I2I UserID"));
        end else begin
            PreviewEntry.Init();
            PreviewEntry."I2I Document Type" := DocumentType;
            PreviewEntry."I2I Document No." := DocumentNo;
            PreviewEntry."I2I Event Type" := PreviewEntry."I2I Event Type"::Preview;
        end;
        PreviewEntry."I2I Message" := CopyStr(MessageText, 1, MaxStrLen(PreviewEntry."I2I Message"));
        Clear(PreviewEntry."I2I Request Payload");
        if PayloadText <> '' then begin
            PreviewEntry."I2I Request Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
            OutStr.WriteText(PayloadText);
        end;
        if PreviewEntry."I2I Entry No." <> 0 then
            PreviewEntry.Modify(true)
        else
            PreviewEntry.Insert(true);
        exit(PreviewEntry."I2I Entry No.");
    end;

    procedure FindLatestPayloadEntry(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; var LogEntry: Record "I2I E-Invoice Log Entry"): Boolean
    begin
        // newest entry of the document that has a request JSON, whether from a send or a preview
        LogEntry.Reset();
        LogEntry.SetCurrentKey("I2I Entry No.");
        LogEntry.Ascending(false);
        LogEntry.SetRange("I2I Document Type", DocumentType);
        LogEntry.SetRange("I2I Document No.", DocumentNo);
        if LogEntry.FindSet() then
            repeat
                LogEntry.CalcFields("I2I Request Payload");
                if LogEntry."I2I Request Payload".HasValue() then
                    exit(true);
            until LogEntry.Next() = 0;
        exit(false);
    end;

    procedure ReadReport(ReportText: Text; var ClientTransmissionID: Text; var ResponseCode: Text; var MessageText: Text): Boolean
    var
        ReportJson: JsonObject;
        DocumentResponseToken: JsonToken;
        DocumentResponseJson: JsonObject;
        ResponseToken: JsonToken;
        ResponseJson: JsonObject;
        DocumentResponsesToken: JsonToken;
        DocumentResponses: JsonArray;
        DocumentReferencesToken: JsonToken;
        DocumentReferences: JsonArray;
        DocumentReferenceToken: JsonToken;
        DocumentReferenceJson: JsonObject;
        DocumentTypeToken: JsonToken;
        DocumentIdentifierToken: JsonToken;
        DescriptionText: Text;
        RuleErrors: Text;
        StageCode: Text;
        StageDescription: Text;
    begin
        if not ReportJson.ReadFrom(ReportText) then
            exit(false);

        if ReportJson.Get('documentResponses', DocumentResponsesToken) then begin
            DocumentResponses := DocumentResponsesToken.AsArray();
            if DocumentResponses.Count() > 0 then begin
                DocumentResponses.Get(0, DocumentResponseToken);
                DocumentResponseJson := DocumentResponseToken.AsObject();
            end;
        end;

        if DocumentResponseJson.Get('documentReferences', DocumentReferencesToken) then begin
            DocumentReferences := DocumentReferencesToken.AsArray();
            foreach DocumentReferenceToken in DocumentReferences do begin
                DocumentReferenceJson := DocumentReferenceToken.AsObject();
                if DocumentReferenceJson.Get('documentTypeCode', DocumentTypeToken) then
                    if DocumentTypeToken.AsValue().AsText() = 'clientTransmissionId' then
                        if DocumentReferenceJson.Get('id', DocumentIdentifierToken) then
                            ClientTransmissionID := CopyStr(DocumentIdentifierToken.AsValue().AsText(), 1, MaxStrLen(ClientTransmissionID));
            end;
        end;

        if not DocumentResponseJson.Get('response', ResponseToken) then begin
            ResponseCode := '';
            MessageText := StrSubstNo(ReportUnknownMsg, ResponseCode);
            exit(true);
        end;

        ResponseJson := ResponseToken.AsObject();
        if not ResponseJson.Get('responseCode', DocumentTypeToken) then begin
            ResponseCode := '';
            MessageText := StrSubstNo(ReportUnknownMsg, ResponseCode);
            exit(true);
        end;
        ResponseCode := DocumentTypeToken.AsValue().AsText();

        case ResponseCode of
            'DELIVERED':
                begin
                    DescriptionText := ReadDescriptions(ResponseJson);
                    MessageText := StrSubstNo(ReportDeliveredMsg, DescriptionText);
                end;
            'FAILED':
                begin
                    StageCode := ReadLastStatusCode(ResponseJson);
                    StageDescription := ReadLastStatusDescription(ResponseJson);
                    RuleErrors := ReadRuleErrors(DocumentResponseJson);
                    if RuleErrors = '' then
                        RuleErrors := ReadDescriptions(ResponseJson);
                    MessageText := StrSubstNo(ReportFailedMsg, StageCode, RuleErrors, StageDescription);
                end;
            else
                MessageText := StrSubstNo(ReportUnknownMsg, ResponseCode);
        end;
        exit(true);
    end;

    procedure SaveReport(EntryNo: Integer; ReportText: Text)
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        OutStr: OutStream;
    begin
        LogEntry.Get(EntryNo);
        LogEntry."I2I Report Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(ReportText);
        LogEntry.Modify();
    end;

    procedure LogUnmatchedReport(ReportText: Text; MessageText: Text; EventID: Text): Integer
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        OutStr: OutStream;
    begin
        LogEntry.Init();
        LogEntry."I2I Event Type" := LogEntry."I2I Event Type"::"Report Unmatched";
        LogEntry."I2I Status" := LogEntry."I2I Status"::Error;
        LogEntry."I2I HTTP Status Code" := 200;
        LogEntry."I2I Event ID" := CopyStr(EventID, 1, MaxStrLen(LogEntry."I2I Event ID"));
        LogEntry."I2I Message" := CopyStr(MessageText, 1, MaxStrLen(LogEntry."I2I Message"));
        LogEntry."I2I Report Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(ReportText);
        LogEntry.Insert(true);
        exit(LogEntry."I2I Entry No.");
    end;

    procedure MarkAcknowledged(EntryNo: Integer)
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        AcknowledgementEntry: Record "I2I E-Invoice Log Entry";
    begin
        LogEntry.Get(EntryNo);
        AcknowledgementEntry.Init();
        AcknowledgementEntry."I2I Document Type" := LogEntry."I2I Document Type";
        AcknowledgementEntry."I2I Document No." := LogEntry."I2I Document No.";
        AcknowledgementEntry."I2I Event Type" := AcknowledgementEntry."I2I Event Type"::"Report Acknowledged";
        AcknowledgementEntry."I2I Status" := LogEntry."I2I Status";
        AcknowledgementEntry."I2I Client Transmission ID" := LogEntry."I2I Client Transmission ID";
        AcknowledgementEntry."I2I Transmission ID" := LogEntry."I2I Transmission ID";
        AcknowledgementEntry."I2I Event ID" := LogEntry."I2I Event ID";
        AcknowledgementEntry."I2I HTTP Status Code" := 204;
        AcknowledgementEntry."I2I Message" := LogEntry."I2I Message";
        AcknowledgementEntry.Insert(true);
    end;

    local procedure ReadDescriptions(ResponseJson: JsonObject): Text
    var
        DescriptionsToken: JsonToken;
        Descriptions: JsonArray;
    begin
        if not ResponseJson.Get('descriptions', DescriptionsToken) then
            exit('');
        Descriptions := DescriptionsToken.AsArray();
        exit(JoinDescriptions(Descriptions));
    end;

    local procedure ReadLastStatusCode(ResponseJson: JsonObject): Text
    var
        StatusesToken: JsonToken;
        Statuses: JsonArray;
        StatusToken: JsonToken;
        StatusJson: JsonObject;
        CodeToken: JsonToken;
    begin
        if not ResponseJson.Get('statuses', StatusesToken) then
            exit('');
        Statuses := StatusesToken.AsArray();
        if Statuses.Count() = 0 then
            exit('');
        Statuses.Get(Statuses.Count() - 1, StatusToken);
        StatusJson := StatusToken.AsObject();
        if StatusJson.Get('conditionCode', CodeToken) then
            exit(CodeToken.AsValue().AsText());
        exit('');
    end;

    local procedure ReadLastStatusDescription(ResponseJson: JsonObject): Text
    var
        StatusesToken: JsonToken;
        Statuses: JsonArray;
        StatusToken: JsonToken;
        StatusJson: JsonObject;
    begin
        if not ResponseJson.Get('statuses', StatusesToken) then
            exit('');
        Statuses := StatusesToken.AsArray();
        if Statuses.Count() = 0 then
            exit('');
        Statuses.Get(Statuses.Count() - 1, StatusToken);
        StatusJson := StatusToken.AsObject();
        exit(ReadDescriptions(StatusJson));
    end;

    local procedure ReadRuleErrors(DocumentResponseJson: JsonObject): Text
    var
        LineResponsesToken: JsonToken;
        LineResponses: JsonArray;
        LineResponseToken: JsonToken;
        LineResponseJson: JsonObject;
        ResponsesToken: JsonToken;
        Responses: JsonArray;
        ResponseToken: JsonToken;
        ResponseJson: JsonObject;
        ResponseCodeToken: JsonToken;
        DescriptionsToken: JsonToken;
        Descriptions: JsonArray;
        RuleErrors: Text;
    begin
        if not DocumentResponseJson.Get('lineResponses', LineResponsesToken) then
            exit('');

        LineResponses := LineResponsesToken.AsArray();

        foreach LineResponseToken in LineResponses do begin
            LineResponseJson := LineResponseToken.AsObject();

            if LineResponseJson.Get('responses', ResponsesToken) then begin
                Responses := ResponsesToken.AsArray();

                foreach ResponseToken in Responses do begin
                    ResponseJson := ResponseToken.AsObject();

                    if ResponseJson.Get('responseCode', ResponseCodeToken) then
                        if ResponseJson.Get('descriptions', DescriptionsToken) then begin
                            Descriptions := DescriptionsToken.AsArray();

                            if RuleErrors <> '' then
                                RuleErrors += '; ';

                            RuleErrors += JoinDescriptions(Descriptions);
                        end;
                end;
            end;
        end;

        exit(RuleErrors);
    end;

    local procedure JoinDescriptions(Descriptions: JsonArray): Text
    var
        DescriptionToken: JsonToken;
        DescriptionText: Text;
    begin
        foreach DescriptionToken in Descriptions do begin
            if DescriptionText <> '' then
                DescriptionText += '; ';
            DescriptionText += DescriptionToken.AsValue().AsText();
        end;
        exit(DescriptionText);
    end;

    procedure InsertReportEntry(SendEntryNo: Integer; Status: Enum "I2I E-Invoice Status"; MessageText: Text; ReportText: Text; EventID: Text): Integer
    var
        SendEntry: Record "I2I E-Invoice Log Entry";
        ReportEntry: Record "I2I E-Invoice Log Entry";
        OutStr: OutStream;
    begin
        SendEntry.Get(SendEntryNo);

        ReportEntry.Init();
        ReportEntry."I2I Document Type" := SendEntry."I2I Document Type";
        ReportEntry."I2I Document No." := SendEntry."I2I Document No.";
        ReportEntry."I2I Client Transmission ID" := SendEntry."I2I Client Transmission ID";
        ReportEntry."I2I Transmission ID" := SendEntry."I2I Transmission ID";
        ReportEntry."I2I Event Type" := ReportEntry."I2I Event Type"::"Report Received";
        ReportEntry."I2I Status" := Status;
        ReportEntry."I2I HTTP Status Code" := 200;
        ReportEntry."I2I Event ID" := CopyStr(EventID, 1, MaxStrLen(ReportEntry."I2I Event ID"));
        ReportEntry."I2I Message" := CopyStr(MessageText, 1, MaxStrLen(ReportEntry."I2I Message"));
        ReportEntry."I2I Report Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(ReportText);
        ReportEntry.Insert(true);
        exit(ReportEntry."I2I Entry No.");
    end;

    var
        ResetForRetryMsg: Label 'Document manually reset to Open for Job Queue processing.';
        ResetInProgressMsg: Label 'Previous in-progress attempt closed by a manual reset.';
        WaitingForReportMsg: Label 'Transmission ID %1 is waiting for the report.', Comment = '%1 = transmission ID';
        AlreadyDeliveredMsg: Label 'Transmission ID %1 was already delivered.', Comment = '%1 = transmission ID';
        OutcomeUnknownMsg: Label 'Transmission ID %1 has an unknown outcome; check with Infinite.', Comment = '%1 = transmission ID';
        ReportDeliveredMsg: Label 'Infinite report DELIVERED: %1';
        ReportFailedMsg: Label 'Infinite report FAILED at %1: %2 (%3)';
        ReportUnknownMsg: Label 'Infinite report with unknown response code: %1';
}