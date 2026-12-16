codeunit 50105 "I2I E-Invoice Doc. Processor"
{
    TableNo = "I2I E-Invoice Log Entry";
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD, tabledata "I2I E-Invoice Log Entry" = RMID;

    trigger OnRun()
    begin
        case Rec."I2I Document Type" of
            Enum::"Sales Document Type"::Invoice:
                ProcessInvoice(Rec."I2I Entry No.", Rec."I2I Document No.", Rec."I2I Client Transmission ID");
            Enum::"Sales Document Type"::"Credit Memo":
                ProcessCreditMemo(Rec."I2I Entry No.", Rec."I2I Document No.", Rec."I2I Client Transmission ID");
            else
                Error('Unsupported e-invoice document type %1.', Rec."I2I Document Type");
        end;
    end;

    local procedure ProcessInvoice(EntryNo: Integer; DocumentNo: Code[20]; ClientTransmissionID: Text[100])
    var
        ValidationErrors: List of [Text];
        InvoiceValidator: Codeunit "I2I E-Invoice Validator";
        InvoiceHeader: Record "Sales Invoice Header";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        JSONText: Text;
    begin
        if not InvoiceValidator.ValidateInvoice(DocumentNo, ValidationErrors) then begin
            InvoiceHeader.Get(DocumentNo);
            InvoiceHeader."I2I E-Invoice Status" := InvoiceHeader."I2I E-Invoice Status"::Error;
            InvoiceHeader.Modify();
            LogMgt.UpdateEntry(EntryNo, Enum::"I2I E-Invoice Event Type"::"Validation Failed", Enum::"I2I E-Invoice Status"::Error, 0, '', JoinValidationErrors(ValidationErrors), '', '');
            Commit();
            exit;
        end;

        if not TryBuildInvoiceJSON(DocumentNo, JSONText) then begin
            MarkBuildFailed(Enum::"Sales Document Type"::Invoice, DocumentNo, EntryNo, GetLastErrorText());
            exit;
        end;
        SubmitDocument(EntryNo, DocumentNo, ClientTransmissionID, JSONText, Enum::"Sales Document Type"::Invoice);
    end;

    local procedure ProcessCreditMemo(EntryNo: Integer; DocumentNo: Code[20]; ClientTransmissionID: Text[100])
    var
        ValidationErrors: List of [Text];
        InvoiceValidator: Codeunit "I2I E-Invoice Validator";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        JSONText: Text;
    begin
        if not InvoiceValidator.ValidateCreditMemo(DocumentNo, ValidationErrors) then begin
            CreditMemoHeader.Get(DocumentNo);
            CreditMemoHeader."I2I E-Invoice Status" := CreditMemoHeader."I2I E-Invoice Status"::Error;
            CreditMemoHeader.Modify();
            LogMgt.UpdateEntry(EntryNo, Enum::"I2I E-Invoice Event Type"::"Validation Failed", Enum::"I2I E-Invoice Status"::Error, 0, '', JoinValidationErrors(ValidationErrors), '', '');
            Commit();
            exit;
        end;

        if not TryBuildCreditMemoJSON(DocumentNo, JSONText) then begin
            MarkBuildFailed(Enum::"Sales Document Type"::"Credit Memo", DocumentNo, EntryNo, GetLastErrorText());
            exit;
        end;
        SubmitDocument(EntryNo, DocumentNo, ClientTransmissionID, JSONText, Enum::"Sales Document Type"::"Credit Memo");
    end;

    [TryFunction]
    local procedure TryBuildInvoiceJSON(DocumentNo: Code[20]; var JSONText: Text)
    var
        JSONBuilder: Codeunit "I2I E-Inv. JSON Builder";
    begin
        JSONText := JSONBuilder.BuildInvoiceJSON(DocumentNo);
    end;

    [TryFunction]
    local procedure TryBuildCreditMemoJSON(DocumentNo: Code[20]; var JSONText: Text)
    var
        JSONBuilder: Codeunit "I2I E-Inv. JSON Builder";
    begin
        JSONText := JSONBuilder.BuildCrMemoJSON(DocumentNo);
    end;

    local procedure MarkBuildFailed(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; EntryNo: Integer; ErrorMessage: Text)
    var
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
    begin
        case DocumentType of
            DocumentType::Invoice:
                begin
                    InvoiceHeader.Get(DocumentNo);
                    InvoiceHeader."I2I E-Invoice Status" := InvoiceHeader."I2I E-Invoice Status"::Error;
                    InvoiceHeader.Modify();
                end;
            DocumentType::"Credit Memo":
                begin
                    CreditMemoHeader.Get(DocumentNo);
                    CreditMemoHeader."I2I E-Invoice Status" := CreditMemoHeader."I2I E-Invoice Status"::Error;
                    CreditMemoHeader.Modify();
                end;
        end;

        LogMgt.UpdateEntry(EntryNo, Enum::"I2I E-Invoice Event Type"::"Validation Failed", Enum::"I2I E-Invoice Status"::Error, 0, '', ErrorMessage, '', '');
        Commit();
    end;

    local procedure SubmitDocument(EntryNo: Integer; DocumentNo: Code[20]; ClientTransmissionID: Text[100]; JSONText: Text; DocumentType: Enum "Sales Document Type")
    var
        ExtraHeaders: Dictionary of [Text, Text];
        Setup: Record "I2I E-Invoice Setup";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        ResponseText: Text;
        RelativePath: Text;
        HTTPStatusCode: Integer;
        EventType: Enum "I2I E-Invoice Event Type";
    begin
        if not Setup.Get() then
            Error('E-Invoice setup has not been configured.');
        if Setup.ApplyMissingDefaults() then
            Setup.Modify();
        Setup.CheckConfigured();
        RelativePath := Setup."I2I Submit Path";
        ExtraHeaders.Add('X-EDI-Version', Setup."I2I API Version");
        ExtraHeaders.Add('X-EDI-DocumentType', Setup."I2I Submit Document Type");
        ExtraHeaders.Add('X-EDI-ClientTransmissionId', ClientTransmissionID);
        if Setup."I2I Transmission Channel ID" <> '' then
            ExtraHeaders.Add('X-EDI-ClientTransmissionChannelId', Setup."I2I Transmission Channel ID");

        LogMgt.UpdateEntry(EntryNo, EventType::"Request Sent", Enum::"I2I E-Invoice Status"::"In Progress", 0, '', '', JSONText, '');
        Commit();

        HTTPStatusCode := EInvoiceAPI.SendRequest('POST', RelativePath, JSONText, ExtraHeaders, ResponseText);
        HandleResponse(EntryNo, DocumentNo, DocumentType, HTTPStatusCode, JSONText, ResponseText);
    end;

    local procedure HandleResponse(EntryNo: Integer; DocumentNo: Code[20]; DocumentType: Enum "Sales Document Type"; HTTPStatusCode: Integer; RequestPayload: Text; ResponsePayload: Text)
    var
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        EventType: Enum "I2I E-Invoice Event Type";
        DocumentStatus: Enum "I2I E-Invoice Status";
        LogStatus: Enum "I2I E-Invoice Status";
        TransmissionID: Text;
        MessageText: Text;
    begin
        case HTTPStatusCode of
            202:
                begin
                    EventType := EventType::Receipt;
                    DocumentStatus := DocumentStatus::"In Progress";
                    LogStatus := LogStatus::"In Progress";
                    TransmissionID := ExtractTransmissionID(ResponsePayload);
                    MessageText := 'Document accepted for processing.';
                end;
            302:
                begin
                    EventType := EventType::Duplicate;
                    DocumentStatus := DocumentStatus::"In Progress";
                    LogStatus := LogStatus::"In Progress";
                    TransmissionID := ExtractTransmissionID(ResponsePayload);
                    MessageText := 'Document was already received.';
                end;
            400:
                begin
                    EventType := EventType::Rejected;
                    DocumentStatus := DocumentStatus::Failed;
                    LogStatus := LogStatus::Failed;
                    MessageText := StrSubstNo('The service rejected the document as invalid. Response: %1', CopyStr(ResponsePayload, 1, 250));
                end;
            401, 403:
                begin
                    EventType := EventType::"Technical Error";
                    DocumentStatus := DocumentStatus::Error;
                    LogStatus := LogStatus::Error;
                    MessageText := StrSubstNo('Authorization failed with HTTP status %1.', HTTPStatusCode);
                end;
            else begin
                EventType := EventType::"Technical Error";
                MessageText := StrSubstNo('Document submission failed with HTTP status %1.', HTTPStatusCode);
                if ((HTTPStatusCode = 0) or (HTTPStatusCode = 408) or (HTTPStatusCode = 429) or (HTTPStatusCode >= 500)) and LogMgt.HasTechnicalRetriesRemaining(EntryNo) then begin
                    DocumentStatus := DocumentStatus::Open;
                    LogStatus := LogStatus::"In Progress";
                    MessageText := MessageText + ' A technical retry is scheduled.';
                end else begin
                    DocumentStatus := DocumentStatus::Error;
                    LogStatus := LogStatus::Error;
                end;
            end;
        end;

        SetDocumentStatus(DocumentType, DocumentNo, DocumentStatus);
        LogMgt.UpdateEntry(EntryNo, EventType, LogStatus, HTTPStatusCode, TransmissionID, MessageText, '', ResponsePayload);
        Commit();
    end;

    local procedure SetDocumentStatus(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; DocumentStatus: Enum "I2I E-Invoice Status")
    var
        InvoiceHeader: Record "Sales Invoice Header";
        CreditMemoHeader: Record "Sales Cr.Memo Header";
    begin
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
    end;

    local procedure JoinValidationErrors(ValidationErrors: List of [Text]): Text
    var
        ValidationError: Text;
        ValidationMessage: Text;
    begin
        foreach ValidationError in ValidationErrors do begin
            if ValidationMessage <> '' then
                ValidationMessage := ValidationMessage + '; ';
            ValidationMessage := ValidationMessage + ValidationError;
        end;
        exit(ValidationMessage);
    end;

    local procedure ExtractTransmissionID(ResponsePayload: Text): Text
    var
        ResponseJSON: JsonObject;
        Token: JsonToken;
    begin
        if not ResponseJSON.ReadFrom(ResponsePayload) then
            exit('');
        if not ResponseJSON.Get('transmissionId', Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    var
        EInvoiceAPI: Codeunit "I2I E-Invoice API Client";
}
