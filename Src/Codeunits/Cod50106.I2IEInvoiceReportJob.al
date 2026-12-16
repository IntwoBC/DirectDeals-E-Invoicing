codeunit 50106 "I2I E-Invoice Report Job"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD, tabledata "I2I E-Invoice Log Entry" = RIM;

    trigger OnRun()
    var
        APIClient: Codeunit "I2I E-Invoice API Client";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        Setup: Record "I2I E-Invoice Setup";
        ReportText: Text;
        EventID: Text;
        CorrelationID: Text;
        ClientTransmissionID: Text;
        ResponseCode: Text;
        MessageText: Text;
        EntryNo: Integer;
        HTTPStatusCode: Integer;
        ReportCount: Integer;
        MaxReportsPerRun: Integer;
    begin
        if not Setup.Get() then
            Error(SetupMissingMsg);
        MaxReportsPerRun := Setup."I2I Max Reports per Run";
        if MaxReportsPerRun <= 0 then
            MaxReportsPerRun := 50;

        repeat
            ReportCount += 1;
            HTTPStatusCode := APIClient.GetNextReport(ReportText, EventID, CorrelationID);
            if HTTPStatusCode = 204 then
                exit;
            if HTTPStatusCode <> 200 then
                Error(PollFailedMsg, HTTPStatusCode);

            EntryNo := FindReportEntry(EventID);

            if EntryNo <> 0 then begin
                if not AcknowledgeReport(APIClient, LogMgt, EntryNo, EventID) then
                    exit;
                continue;
            end;

            if not LogMgt.ReadReport(ReportText, ClientTransmissionID, ResponseCode, MessageText) then begin
                EntryNo := LogUnmatchedReport(LogMgt, ReportText, InvalidJsonMsg, EventID);
                if not AcknowledgeReport(APIClient, LogMgt, EntryNo, EventID) then
                    exit;
                continue;
            end;

            EntryNo := FindEntry(ClientTransmissionID, CorrelationID);
            if EntryNo = 0 then begin
                EntryNo := LogUnmatchedReport(LogMgt, ReportText, UnmatchedMsg, EventID);
                if not AcknowledgeReport(APIClient, LogMgt, EntryNo, EventID) then
                    exit;
                continue;
            end;

            if not ProcessReport(LogMgt, EntryNo, ReportText, EventID, ResponseCode, MessageText) then
                exit;
        until ReportCount >= MaxReportsPerRun;
    end;

    local procedure FindEntry(ClientTransmissionID: Text; CorrelationID: Text): Integer
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
    begin
        if ClientTransmissionID <> '' then begin
            LogEntry.SetRange("I2I Client Transmission ID", ClientTransmissionID);
            if LogEntry.FindFirst() then
                exit(LogEntry."I2I Entry No.");
        end;

        if CorrelationID = '' then
            exit(0);

        LogEntry.Reset();
        LogEntry.SetRange("I2I Transmission ID", CorrelationID);
        if LogEntry.FindFirst() then
            exit(LogEntry."I2I Entry No.");

        exit(0);
    end;

    local procedure ProcessReport(var LogMgt: Codeunit "I2I E-Invoice Log Mgt."; EntryNo: Integer; ReportText: Text; EventID: Text; ResponseCode: Text; MessageText: Text): Boolean
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        Status: Enum "I2I E-Invoice Status";
        ReportEntryNo: Integer;
    begin
        LogEntry.Get(EntryNo);

        case ResponseCode of
            'DELIVERED':
                Status := Status::Processed;
            'FAILED':
                Status := Status::Failed;
            else
                Status := Status::Error;
        end;

        ReportEntryNo := LogMgt.InsertReportEntry(EntryNo, Status, MessageText, ReportText, EventID);
        SetDocumentStatus(LogEntry."I2I Document Type", LogEntry."I2I Document No.", ReportEntryNo, Status);
        Commit();

        if not AcknowledgeReport(APIClient, LogMgt, ReportEntryNo, EventID) then
            exit(false);

        exit(true);
    end;

    local procedure IsTerminalStatus(Status: Enum "I2I E-Invoice Status"): Boolean
    begin
        exit((Status = Status::Processed) or (Status = Status::Failed) or (Status = Status::Error));
    end;

    local procedure SetDocumentStatus(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; EntryNo: Integer; Status: Enum "I2I E-Invoice Status")
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
    begin
        LogEntry.SetRange("I2I Document Type", DocumentType);
        LogEntry.SetRange("I2I Document No.", DocumentNo);
        if LogEntry.FindLast() then
            if LogEntry."I2I Entry No." <> EntryNo then
                exit;

        case DocumentType of
            DocumentType::Invoice:
                begin
                    InvoiceHeader.Get(DocumentNo);
                    InvoiceHeader."I2I E-Invoice Status" := Status;
                    InvoiceHeader.Modify();
                end;
            DocumentType::"Credit Memo":
                begin
                    CreditMemoHeader.Get(DocumentNo);
                    CreditMemoHeader."I2I E-Invoice Status" := Status;
                    CreditMemoHeader.Modify();
                end;
        end;
    end;

    local procedure FindReportEntry(EventID: Text): Integer
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
    begin
        if EventID = '' then
            exit(0);

        LogEntry.SetRange("I2I Event ID", EventID);

        if LogEntry.FindFirst() then
            exit(LogEntry."I2I Entry No.");

        exit(0);
    end;

    local procedure LogUnmatchedReport(var LogMgt: Codeunit "I2I E-Invoice Log Mgt."; ReportText: Text; MessageText: Text; EventID: Text): Integer
    var
        EntryNo: Integer;
    begin
        EntryNo := LogMgt.LogUnmatchedReport(ReportText, MessageText, EventID);
        Commit();
        exit(EntryNo);
    end;

    local procedure AcknowledgeReport(var APIClient: Codeunit "I2I E-Invoice API Client"; var LogMgt: Codeunit "I2I E-Invoice Log Mgt."; EntryNo: Integer; EventID: Text): Boolean
    var
        HTTPStatusCode: Integer;
    begin
        HTTPStatusCode := APIClient.AcknowledgeReport(EventID);
        if HTTPStatusCode <> 204 then
            Error(AcknowledgeFailedMsg, EventID, HTTPStatusCode);
        LogMgt.MarkAcknowledged(EntryNo);
        Commit();
        exit(true);
    end;

    var
        APIClient: Codeunit "I2I E-Invoice API Client";
        SetupMissingMsg: Label 'E-Invoice setup has not been configured.';
        InvalidJsonMsg: Label 'The response report is not valid JSON.';
        UnmatchedMsg: Label 'The response report could not be matched to a document.';
        PollFailedMsg: Label 'The report poll request failed with HTTP status %1.';
        AcknowledgeFailedMsg: Label 'Acknowledgement failed for report event %1 with HTTP status %2.';
}
