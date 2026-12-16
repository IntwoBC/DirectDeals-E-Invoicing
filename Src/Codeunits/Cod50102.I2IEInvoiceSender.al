codeunit 50102 "I2I E-Invoice Sender"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD, tabledata "I2I E-Invoice Log Entry" = R;

    trigger OnRun()
    var
        Setup: Record "I2I E-Invoice Setup";
        ProcessedCount: Integer;
        MaxDocumentsPerRun: Integer;
    begin
        if not Setup.Get() then
            exit;
        MaxDocumentsPerRun := Setup."I2I Max Documents per Run";
        if MaxDocumentsPerRun <= 0 then
            MaxDocumentsPerRun := 50;
        SendEInvoice(ProcessedCount, MaxDocumentsPerRun);
        SendECreditNote(ProcessedCount, MaxDocumentsPerRun);
    end;

    procedure ProcessSingleDocument(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20])
    var
        Setup: Record "I2I E-Invoice Setup";
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
    begin
        if not Setup.Get() then
            Error(SetupMissingErr);

        case DocumentType of
            DocumentType::Invoice:
                begin
                    if not InvoiceHeader.Get(DocumentNo) then
                        Error(DocumentNotFoundErr, DocumentNo);
                    if InvoiceHeader."I2I E-Invoice Status" <> InvoiceHeader."I2I E-Invoice Status"::Open then
                        Error(DocumentNotOpenErr, DocumentNo);
                    ProcessInvoice(InvoiceHeader);
                end;
            DocumentType::"Credit Memo":
                begin
                    if not CreditMemoHeader.Get(DocumentNo) then
                        Error(DocumentNotFoundErr, DocumentNo);
                    if CreditMemoHeader."I2I E-Invoice Status" <> CreditMemoHeader."I2I E-Invoice Status"::Open then
                        Error(DocumentNotOpenErr, DocumentNo);
                    ProcessCreditNote(CreditMemoHeader);
                end;
            else
                Error(UnsupportedDocumentTypeErr, DocumentType);
        end;
    end;

    procedure UpdateDocumentStatus(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; DocumentStatus: Enum "I2I E-Invoice Status")
    var
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
    begin
        case DocumentType of
            DocumentType::Invoice:
                begin
                    InvoiceHeader.Get(DocumentNo);
                    InvoiceHeader."I2I E-Invoice Status" := DocumentStatus;
                    InvoiceHeader.Modify(true);
                end;
            DocumentType::"Credit Memo":
                begin
                    CreditMemoHeader.Get(DocumentNo);
                    CreditMemoHeader."I2I E-Invoice Status" := DocumentStatus;
                    CreditMemoHeader.Modify(true);
                end;
            else
                Error(UnsupportedDocumentTypeErr, DocumentType);
        end;
    end;

    procedure ReopenDocumentForFTA(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20])
    var
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
    begin
        case DocumentType of
            DocumentType::Invoice:
                begin
                    if not InvoiceHeader.Get(DocumentNo) then
                        Error(DocumentNotFoundErr, DocumentNo);
                    InvoiceHeader."I2I Send to FTA" := true;
                    InvoiceHeader."I2I E-Invoice Status" := InvoiceHeader."I2I E-Invoice Status"::Open;
                    InvoiceHeader.Modify(true);
                end;
            DocumentType::"Credit Memo":
                begin
                    if not CreditMemoHeader.Get(DocumentNo) then
                        Error(DocumentNotFoundErr, DocumentNo);
                    CreditMemoHeader."I2I Send to FTA" := true;
                    CreditMemoHeader."I2I E-Invoice Status" := CreditMemoHeader."I2I E-Invoice Status"::Open;
                    CreditMemoHeader.Modify(true);
                end;
            else
                Error(UnsupportedDocumentTypeErr, DocumentType);
        end;
    end;

    local procedure SendEInvoice(var ProcessedCount: Integer; MaxDocumentsPerRun: Integer)
    var
        Setup: Record "I2I E-Invoice Setup";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        DocumentNos: List of [Code[20]];
        DocumentNo: Code[20];
    begin
        SalesInvoiceHeader.SetRange("I2I E-Invoice Status", Enum::"I2I E-Invoice Status"::Open);
        SalesInvoiceHeader.SetRange("I2I Send to FTA", true);
        if SalesInvoiceHeader.FindSet() then
            repeat
                if Setup.IsEInvoicingActive(SalesInvoiceHeader."Posting Date") then begin
                    DocumentNos.Add(SalesInvoiceHeader."No.");
                    ProcessedCount += 1;
                end;
            until (SalesInvoiceHeader.Next() = 0) or (ProcessedCount >= MaxDocumentsPerRun);

        foreach DocumentNo in DocumentNos do
            if SalesInvoiceHeader.Get(DocumentNo) then
                if SalesInvoiceHeader."I2I E-Invoice Status" = SalesInvoiceHeader."I2I E-Invoice Status"::Open then
                    ProcessInvoice(SalesInvoiceHeader);
    end;

    local procedure SendECreditNote(var ProcessedCount: Integer; MaxDocumentsPerRun: Integer)
    var
        Setup: Record "I2I E-Invoice Setup";
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
        DocumentNos: List of [Code[20]];
        DocumentNo: Code[20];
    begin
        if ProcessedCount >= MaxDocumentsPerRun then
            exit;

        SalesCrMemoHeader.SetRange("I2I E-Invoice Status", Enum::"I2I E-Invoice Status"::Open);
        SalesCrMemoHeader.SetRange("I2I Send to FTA", true);
        if SalesCrMemoHeader.FindSet() then
            repeat
                // the same go-live / testing-period rule as posting
                if Setup.IsEInvoicingActive(SalesCrMemoHeader."Posting Date") then begin
                    DocumentNos.Add(SalesCrMemoHeader."No.");
                    ProcessedCount += 1;
                end;
            until (SalesCrMemoHeader.Next() = 0) or (ProcessedCount >= MaxDocumentsPerRun);

        foreach DocumentNo in DocumentNos do
            if SalesCrMemoHeader.Get(DocumentNo) then
                if SalesCrMemoHeader."I2I E-Invoice Status" = SalesCrMemoHeader."I2I E-Invoice Status"::Open then
                    ProcessCreditNote(SalesCrMemoHeader);
    end;

    local procedure ProcessInvoice(var SalesInvoiceHeader: Record "Sales Invoice Header")
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        EntryNo: Integer;
    begin
        if SalesInvoiceHeader."I2I E-Invoice Status" <> SalesInvoiceHeader."I2I E-Invoice Status"::Open then
            exit;

        EntryNo := LogMgt.StartEntry(Enum::"Sales Document Type"::Invoice, SalesInvoiceHeader."No.");
        LogEntry.Get(EntryNo);
        SalesInvoiceHeader."I2I E-Invoice Status" := SalesInvoiceHeader."I2I E-Invoice Status"::"In Progress";
        SalesInvoiceHeader.Modify();
        Commit();

        if not Codeunit.Run(Codeunit::"I2I E-Invoice Doc. Processor", LogEntry) then
            HandleProcessError(Enum::"Sales Document Type"::Invoice, SalesInvoiceHeader."No.", EntryNo, GetLastErrorText());
    end;

    local procedure ProcessCreditNote(var SalesCrMemoHeader: Record "Sales Cr.Memo Header")
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        EntryNo: Integer;
    begin
        if SalesCrMemoHeader."I2I E-Invoice Status" <> SalesCrMemoHeader."I2I E-Invoice Status"::Open then
            exit;

        EntryNo := LogMgt.StartEntry(Enum::"Sales Document Type"::"Credit Memo", SalesCrMemoHeader."No.");
        LogEntry.Get(EntryNo);
        SalesCrMemoHeader."I2I E-Invoice Status" := SalesCrMemoHeader."I2I E-Invoice Status"::"In Progress";
        SalesCrMemoHeader.Modify();
        Commit();

        if not Codeunit.Run(Codeunit::"I2I E-Invoice Doc. Processor", LogEntry) then
            HandleProcessError(Enum::"Sales Document Type"::"Credit Memo", SalesCrMemoHeader."No.", EntryNo, GetLastErrorText());
    end;

    local procedure HandleProcessError(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; EntryNo: Integer; ErrorMessage: Text)
    var
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
        LogEntry: Record "I2I E-Invoice Log Entry";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        DocumentStatus: Enum "I2I E-Invoice Status";
        LogStatus: Enum "I2I E-Invoice Status";
        EventType: Enum "I2I E-Invoice Event Type";
    begin
        LogEntry.Get(EntryNo);
        if LogEntry."I2I Event Type" <> LogEntry."I2I Event Type"::"Request Sent" then begin
            EventType := EventType::"Validation Failed";
            DocumentStatus := DocumentStatus::Error;
            LogStatus := LogStatus::Error;
        end else begin
            EventType := EventType::"Technical Error";
            if LogMgt.HasTechnicalRetriesRemaining(EntryNo) then begin
                DocumentStatus := DocumentStatus::Open;
                LogStatus := LogStatus::"In Progress";
            end else begin
                DocumentStatus := DocumentStatus::Error;
                LogStatus := LogStatus::Error;
            end;
        end;

        case DocumentType of
            DocumentType::Invoice:
                begin
                    InvoiceHeader.Get(DocumentNo);
                    InvoiceHeader."I2I E-Invoice Status" := DocumentStatus;
                    InvoiceHeader.Modify();
                end;
            DocumentType::"Credit Memo":
                begin
                    CreditMemoHeader.Get(DocumentNo);
                    CreditMemoHeader."I2I E-Invoice Status" := DocumentStatus;
                    CreditMemoHeader.Modify();
                end;
        end;

        LogMgt.UpdateEntry(EntryNo, EventType, LogStatus, 0, '', ErrorMessage, '', '');
        Commit();
    end;

    var
        SetupMissingErr: Label 'E-Invoice setup has not been configured.';
        DocumentNotFoundErr: Label 'Posted document %1 was not found.', Comment = '%1 = document number';
        DocumentNotOpenErr: Label 'Posted document %1 must have E-Invoice Status Open before it can be processed.', Comment = '%1 = document number';
        UnsupportedDocumentTypeErr: Label 'Document type %1 cannot be processed as an e-invoice.', Comment = '%1 = document type';
}
