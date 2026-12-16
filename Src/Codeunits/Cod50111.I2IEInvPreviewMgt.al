codeunit 50111 "I2I E-Inv. Preview Mgt."
{
    // Fills the two temporary preview tables: the latest JSON (from the log, or built now and logged as a
    // Preview entry), the current validation errors per line and Infinite's last rejection.
    Permissions = tabledata "I2I E-Invoice Log Entry" = RIM;

    procedure OpenPreview(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20])
    var
        PreviewPage: Page "I2I E-Invoice Preview";
    begin
        PreviewPage.SetDocument(DocumentType, DocumentNo);
        PreviewPage.Run();
    end;

    procedure LoadPreview(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; ForceRefresh: Boolean; var PreviewHeader: Record "I2I E-Inv. Preview Header"; var PreviewLine: Record "I2I E-Inv. Preview Line")
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
        Validator: Codeunit "I2I E-Invoice Validator";
        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
        Root: JsonObject;
        Errors: List of [Text];
        LineErrors: Dictionary of [Integer, Text];
        LineNos: List of [Integer];
        JsonText: Text;
        ErrorText: Text;
        PreviewEntryNo: Integer;
    begin
        PreviewHeader.DeleteAll();
        PreviewLine.DeleteAll();

        // 1. current validation errors, always live
        case DocumentType of
            DocumentType::Invoice:
                Validator.ValidateInvoice(DocumentNo, Errors);
            DocumentType::"Credit Memo":
                Validator.ValidateCreditMemo(DocumentNo, Errors);
            else
                Error(UnsupportedDocumentTypeErr, DocumentType);
        end;
        if Errors.Count() > 0 then
            ErrorText := Validator.FormatValidationErrors(Errors);
        Validator.GetLineErrors(LineErrors);

        // 2. the JSON: latest one from the log, or build it now and log it as a Preview entry
        PreviewHeader.Init();
        PreviewHeader."Entry No." := 1;
        PreviewHeader."Document Type" := DocumentType;
        PreviewHeader."Document No." := DocumentNo;
        if not ForceRefresh and LogMgt.FindLatestPayloadEntry(DocumentType, DocumentNo, LogEntry) then begin
            JsonText := ReadPayload(LogEntry);
            PreviewHeader."Source Info" := CopyStr(StrSubstNo(FromLogLbl, LogEntry."I2I Entry No.", LogEntry."I2I Event Type", LogEntry."I2I Entry Date Time"), 1, MaxStrLen(PreviewHeader."Source Info"));
        end else
            if Errors.Count() > 0 then begin
                PreviewEntryNo := LogMgt.InsertPreviewEntry(DocumentType, DocumentNo, '', JoinErrors(Errors));
                PreviewHeader."Source Info" := CopyStr(StrSubstNo(NoJsonLbl, PreviewEntryNo), 1, MaxStrLen(PreviewHeader."Source Info"));
            end else
                if TryBuildJSON(DocumentType, DocumentNo, JsonText) then begin
                    PreviewEntryNo := LogMgt.InsertPreviewEntry(DocumentType, DocumentNo, JsonText, PreviewBuiltMsg);
                    PreviewHeader."Source Info" := CopyStr(StrSubstNo(BuiltNowLbl, PreviewEntryNo), 1, MaxStrLen(PreviewHeader."Source Info"));
                end else begin
                    ErrorText := GetLastErrorText();
                    Clear(JsonText);
                    PreviewEntryNo := LogMgt.InsertPreviewEntry(DocumentType, DocumentNo, '', ErrorText);
                    PreviewHeader."Source Info" := CopyStr(StrSubstNo(NoJsonLbl, PreviewEntryNo), 1, MaxStrLen(PreviewHeader."Source Info"));
                end;

        // 3. header record
        PreviewHeader."E-Invoice Status" := GetDocumentStatus(DocumentType, DocumentNo);
        PreviewHeader."Validation Errors" := CopyStr(ErrorText, 1, MaxStrLen(PreviewHeader."Validation Errors"));
        PreviewHeader."Infinite Message" := CopyStr(GetLastInfiniteRejection(DocumentType, DocumentNo), 1, MaxStrLen(PreviewHeader."Infinite Message"));
        PreviewHeader."Has Errors" := (PreviewHeader."Validation Errors" <> '') or (PreviewHeader."Infinite Message" <> '');
        PreviewHeader."Has JSON" := (JsonText <> '') and Root.ReadFrom(JsonText);
        if PreviewHeader."Has JSON" then begin
            WritePayload(PreviewHeader, JsonText);
            FillHeader(PreviewHeader, Root);
        end;
        PreviewHeader.Insert();

        // 4. lines and tax rows; JSON line n is BC line n because both use the builder's filters and order
        CollectLineNos(DocumentType, DocumentNo, LineNos);
        if PreviewHeader."Has JSON" then begin
            FillLinesFromJson(Root, LineNos, LineErrors, PreviewLine);
            FillTaxFromJson(Root, PreviewLine);
        end else
            // no JSON: show the posted lines themselves, so the per-line errors are still visible
            FillLinesFromDocument(DocumentType, DocumentNo, LineErrors, PreviewLine);
    end;

    procedure GetText(Source: JsonObject; Path: Text): Text
    var
        Token: JsonToken;
    begin
        // a missing property shows as blank instead of raising an error
        if not Source.SelectToken('$.' + Path, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    local procedure FillHeader(var PreviewHeader: Record "I2I E-Inv. Preview Header"; Root: JsonObject)
    var
        Header: Text;
        Seller: Text;
        Buyer: Text;
        Summary: Text;
    begin
        Header := 'Invoice.InvoiceHeader.';
        PreviewHeader."Invoice Number" := Fit(GetText(Root, Header + 'InvoiceNumber'), MaxStrLen(PreviewHeader."Invoice Number"));
        PreviewHeader."Government Document No." := Fit(GetText(Root, Header + 'GovernmentDocumentNumber'), MaxStrLen(PreviewHeader."Government Document No."));
        PreviewHeader."Transaction Type" := Fit(GetText(Root, Header + 'TransactionType'), MaxStrLen(PreviewHeader."Transaction Type"));
        PreviewHeader."Invoice Purpose" := Fit(GetText(Root, Header + 'InvoicePurposeCoded'), MaxStrLen(PreviewHeader."Invoice Purpose"));
        PreviewHeader."Issue Date" := Fit(GetText(Root, Header + 'InvoiceIssueDate'), MaxStrLen(PreviewHeader."Issue Date"));
        PreviewHeader."Due Date" := Fit(GetText(Root, Header + 'InvoiceDueDate'), MaxStrLen(PreviewHeader."Due Date"));
        PreviewHeader.Currency := Fit(GetText(Root, Header + 'InvoiceCurrencyCoded'), MaxStrLen(PreviewHeader.Currency));
        PreviewHeader."Tax Currency" := Fit(GetText(Root, Header + 'TaxCurrencyCoded'), MaxStrLen(PreviewHeader."Tax Currency"));
        PreviewHeader."Exchange Rate" := Fit(GetText(Root, Header + 'TaxExchangeRate.CalculationRate'), MaxStrLen(PreviewHeader."Exchange Rate"));
        PreviewHeader."Customer Reference" := Fit(GetText(Root, Header + 'InvIdInCustomerSys'), MaxStrLen(PreviewHeader."Customer Reference"));
        PreviewHeader."Preceding Invoice No." := Fit(GetText(Root, Header + 'PrecedingInvoiceReference.PrecedingInvoiceNumber'), MaxStrLen(PreviewHeader."Preceding Invoice No."));
        PreviewHeader."Preceding Invoice Date" := Fit(GetText(Root, Header + 'PrecedingInvoiceReference.PrecedingInvoiceIssueDate'), MaxStrLen(PreviewHeader."Preceding Invoice Date"));
        PreviewHeader."Credit Note Reason" := Fit(GetText(Root, Header + 'CreditNoteReasonCode'), MaxStrLen(PreviewHeader."Credit Note Reason"));
        PreviewHeader."Payment Means Code" := Fit(GetText(Root, Header + 'PaymentMethod.Code'), MaxStrLen(PreviewHeader."Payment Means Code"));
        PreviewHeader."Payment Method" := Fit(GetText(Root, Header + 'PaymentMethod.Description'), MaxStrLen(PreviewHeader."Payment Method"));
        PreviewHeader."Payment Terms" := Fit(GetText(Root, Header + 'PaymentTermsNote'), MaxStrLen(PreviewHeader."Payment Terms"));
        PreviewHeader.IBAN := Fit(GetText(Root, Header + 'PayeeFinancialAccount.AccountID'), MaxStrLen(PreviewHeader.IBAN));
        PreviewHeader."Account Name" := Fit(GetText(Root, Header + 'PayeeFinancialAccount.AccountName'), MaxStrLen(PreviewHeader."Account Name"));
        PreviewHeader.SWIFT := Fit(GetText(Root, Header + 'PayeeFinancialAccount.BranchID'), MaxStrLen(PreviewHeader.SWIFT));

        Seller := 'Invoice.InvoiceParty.SellerParty.';
        PreviewHeader."Seller TRN" := Fit(GetText(Root, Seller + 'TaxID'), MaxStrLen(PreviewHeader."Seller TRN"));
        PreviewHeader."Seller Endpoint" := Fit(GetEndpoint(Root, Seller), MaxStrLen(PreviewHeader."Seller Endpoint"));
        PreviewHeader."Seller Registered Name" := Fit(GetText(Root, Seller + 'RegisteredName'), MaxStrLen(PreviewHeader."Seller Registered Name"));
        PreviewHeader."Seller Name" := Fit(GetText(Root, Seller + 'Name'), MaxStrLen(PreviewHeader."Seller Name"));
        PreviewHeader."Seller Street" := Fit(GetText(Root, Seller + 'Street'), MaxStrLen(PreviewHeader."Seller Street"));
        PreviewHeader."Seller City" := Fit(GetText(Root, Seller + 'City'), MaxStrLen(PreviewHeader."Seller City"));
        PreviewHeader."Seller Postal Code" := Fit(GetText(Root, Seller + 'PostalCode'), MaxStrLen(PreviewHeader."Seller Postal Code"));
        PreviewHeader."Seller Emirate" := Fit(GetText(Root, Seller + 'State'), MaxStrLen(PreviewHeader."Seller Emirate"));
        PreviewHeader."Seller Country" := Fit(GetText(Root, Seller + 'Country'), MaxStrLen(PreviewHeader."Seller Country"));
        PreviewHeader."Seller Registration No." := Fit(GetText(Root, Seller + 'NationalIdentificationNr'), MaxStrLen(PreviewHeader."Seller Registration No."));
        PreviewHeader."Seller Contact" := Fit(GetContact(Root, Seller), MaxStrLen(PreviewHeader."Seller Contact"));

        Buyer := 'Invoice.InvoiceParty.BuyerParty.';
        PreviewHeader."Buyer TRN" := Fit(GetText(Root, Buyer + 'TaxID'), MaxStrLen(PreviewHeader."Buyer TRN"));
        PreviewHeader."Buyer Endpoint" := Fit(GetEndpoint(Root, Buyer), MaxStrLen(PreviewHeader."Buyer Endpoint"));
        PreviewHeader."Buyer Registered Name" := Fit(GetText(Root, Buyer + 'RegisteredName'), MaxStrLen(PreviewHeader."Buyer Registered Name"));
        PreviewHeader."Buyer Name" := Fit(GetText(Root, Buyer + 'Name'), MaxStrLen(PreviewHeader."Buyer Name"));
        PreviewHeader."Buyer Street" := Fit(GetText(Root, Buyer + 'Street'), MaxStrLen(PreviewHeader."Buyer Street"));
        PreviewHeader."Buyer City" := Fit(GetText(Root, Buyer + 'City'), MaxStrLen(PreviewHeader."Buyer City"));
        PreviewHeader."Buyer Postal Code" := Fit(GetText(Root, Buyer + 'PostalCode'), MaxStrLen(PreviewHeader."Buyer Postal Code"));
        PreviewHeader."Buyer Emirate" := Fit(GetText(Root, Buyer + 'State'), MaxStrLen(PreviewHeader."Buyer Emirate"));
        PreviewHeader."Buyer Country" := Fit(GetText(Root, Buyer + 'Country'), MaxStrLen(PreviewHeader."Buyer Country"));
        PreviewHeader."Buyer Registration No." := Fit(GetText(Root, Buyer + 'NationalIdentificationNr'), MaxStrLen(PreviewHeader."Buyer Registration No."));
        PreviewHeader."Buyer Contact" := Fit(GetContact(Root, Buyer), MaxStrLen(PreviewHeader."Buyer Contact"));

        Summary := 'Invoice.InvoiceSummary.';
        PreviewHeader."Lines Net Value" := Fit(GetText(Root, Summary + 'LinesNetValue'), MaxStrLen(PreviewHeader."Lines Net Value"));
        PreviewHeader."Net Value" := Fit(GetText(Root, Summary + 'NetValue'), MaxStrLen(PreviewHeader."Net Value"));
        PreviewHeader."Tax Value" := Fit(GetText(Root, Summary + 'TaxValue'), MaxStrLen(PreviewHeader."Tax Value"));
        PreviewHeader."Gross Value" := Fit(GetText(Root, Summary + 'GrossValue'), MaxStrLen(PreviewHeader."Gross Value"));
        PreviewHeader."Amount Payable" := Fit(GetText(Root, Summary + 'AmountPayable'), MaxStrLen(PreviewHeader."Amount Payable"));
        PreviewHeader."Prices Incl. VAT" := Fit(GetText(Root, Summary + 'TaxIndicator'), MaxStrLen(PreviewHeader."Prices Incl. VAT"));
    end;

    local procedure FillLinesFromJson(Root: JsonObject; LineNos: List of [Integer]; LineErrors: Dictionary of [Integer, Text]; var PreviewLine: Record "I2I E-Inv. Preview Line")
    var
        Items: JsonToken;
        ItemToken: JsonToken;
        Item: JsonObject;
        LineIndex: Integer;
    begin
        if not Root.SelectToken('$.Invoice.InvoiceDetail.Item', Items) or not Items.IsArray() then
            exit;
        foreach ItemToken in Items.AsArray() do begin
            LineIndex += 1;
            Item := ItemToken.AsObject();
            PreviewLine.Init();
            PreviewLine.Kind := PreviewLine.Kind::Line;
            PreviewLine."Line No." := LineIndex;
            if LineIndex <= LineNos.Count() then
                PreviewLine."BC Line No." := LineNos.Get(LineIndex);
            PreviewLine."Item Num" := Fit(GetText(Item, 'ItemNum'), MaxStrLen(PreviewLine."Item Num"));
            PreviewLine."Seller Item ID" := Fit(GetText(Item, 'SellerItemID'), MaxStrLen(PreviewLine."Seller Item ID"));
            PreviewLine.Name := Fit(GetText(Item, 'Name'), MaxStrLen(PreviewLine.Name));
            PreviewLine."Item Category" := Fit(GetText(Item, 'ItemCategory'), MaxStrLen(PreviewLine."Item Category"));
            PreviewLine."HS Code" := Fit(GetText(Item, 'HarmonisedSystemID'), MaxStrLen(PreviewLine."HS Code"));
            PreviewLine.Quantity := Fit(GetText(Item, 'QuantityValue'), MaxStrLen(PreviewLine.Quantity));
            PreviewLine."Unit of Measure" := Fit(GetText(Item, 'UnitOfMeasure'), MaxStrLen(PreviewLine."Unit of Measure"));
            PreviewLine."Unit Price" := Fit(GetText(Item, 'UnitPriceValue'), MaxStrLen(PreviewLine."Unit Price"));
            PreviewLine."Discount per Unit" := Fit(GetText(Item, 'AllowancesAndCharges.Item[0].MonetaryNetAmountChange'), MaxStrLen(PreviewLine."Discount per Unit"));
            PreviewLine."Net Value" := Fit(GetText(Item, 'MonetaryNetValue'), MaxStrLen(PreviewLine."Net Value"));
            PreviewLine."Tax Category" := Fit(GetText(Item, 'TaxCategoryCoded'), MaxStrLen(PreviewLine."Tax Category"));
            PreviewLine."Tax Percent" := Fit(GetText(Item, 'TaxPercent'), MaxStrLen(PreviewLine."Tax Percent"));
            PreviewLine."Tax Amount" := Fit(GetText(Item, 'TaxAmount'), MaxStrLen(PreviewLine."Tax Amount"));
            PreviewLine."Gross Value" := Fit(GetText(Item, 'MonetaryGrossValue'), MaxStrLen(PreviewLine."Gross Value"));
            PreviewLine."Exemption Code" := Fit(GetText(Item, 'LineExemptionReasonCode'), MaxStrLen(PreviewLine."Exemption Code"));
            SetLineErrors(PreviewLine, LineErrors);
            PreviewLine.Insert();
        end;
    end;

    local procedure FillTaxFromJson(Root: JsonObject; var PreviewLine: Record "I2I E-Inv. Preview Line")
    var
        TaxRows: JsonToken;
        TaxToken: JsonToken;
        Tax: JsonObject;
        RowNo: Integer;
    begin
        if not Root.SelectToken('$.Invoice.InvoiceSummary.TaxSummary.Tax', TaxRows) or not TaxRows.IsArray() then
            exit;
        foreach TaxToken in TaxRows.AsArray() do begin
            RowNo += 1;
            Tax := TaxToken.AsObject();
            PreviewLine.Init();
            PreviewLine.Kind := PreviewLine.Kind::Tax;
            PreviewLine."Line No." := RowNo;
            PreviewLine."Tax Category" := Fit(GetText(Tax, 'TaxCategoryCoded'), MaxStrLen(PreviewLine."Tax Category"));
            PreviewLine."Tax Percent" := Fit(GetText(Tax, 'TaxPercent'), MaxStrLen(PreviewLine."Tax Percent"));
            PreviewLine."Taxable Amount" := Fit(GetText(Tax, 'TaxableAmount'), MaxStrLen(PreviewLine."Taxable Amount"));
            PreviewLine."Tax Amount" := Fit(GetText(Tax, 'TaxAmount'), MaxStrLen(PreviewLine."Tax Amount"));
            PreviewLine."Tax Currency" := Fit(GetText(Tax, 'TaxCurrencyCoded'), MaxStrLen(PreviewLine."Tax Currency"));
            PreviewLine."Exemption Code" := Fit(GetText(Tax, 'TaxExemptionReasonCode'), MaxStrLen(PreviewLine."Exemption Code"));
            PreviewLine."Exemption Reason" := Fit(GetText(Tax, 'TaxExemptionReason'), MaxStrLen(PreviewLine."Exemption Reason"));
            // an empty tax category is exactly what Infinite rejects (ibr-079), so flag it
            if PreviewLine."Tax Category" = '' then begin
                PreviewLine.Errors := EmptyTaxCategoryErr;
                PreviewLine."Has Errors" := true;
            end;
            PreviewLine.Insert();
        end;
    end;

    local procedure FillLinesFromDocument(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; LineErrors: Dictionary of [Integer, Text]; var PreviewLine: Record "I2I E-Inv. Preview Line")
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        SalesCrMemoLine: Record "Sales Cr.Memo Line";
    begin
        case DocumentType of
            DocumentType::Invoice:
                begin
                    SalesInvoiceLine.SetRange("Document No.", DocumentNo);
                    SalesInvoiceLine.SetFilter(Type, '<>%1', SalesInvoiceLine.Type::" ");
                    SalesInvoiceLine.SetFilter(Quantity, '<>0');
                    if SalesInvoiceLine.FindSet() then
                        repeat
                            AddDocumentLine(PreviewLine, LineErrors, SalesInvoiceLine."Line No.", SalesInvoiceLine."No.", SalesInvoiceLine.Description, SalesInvoiceLine.Quantity, SalesInvoiceLine."Unit of Measure Code",
                                SalesInvoiceLine."Unit Price", SalesInvoiceLine."Line Discount Amount", SalesInvoiceLine.Amount, SalesInvoiceLine."VAT %", SalesInvoiceLine."Amount Including VAT");
                        until SalesInvoiceLine.Next() = 0;
                end;
            DocumentType::"Credit Memo":
                begin
                    SalesCrMemoLine.SetRange("Document No.", DocumentNo);
                    SalesCrMemoLine.SetFilter(Type, '<>%1', SalesCrMemoLine.Type::" ");
                    SalesCrMemoLine.SetFilter(Quantity, '<>0');
                    if SalesCrMemoLine.FindSet() then
                        repeat
                            AddDocumentLine(PreviewLine, LineErrors, SalesCrMemoLine."Line No.", SalesCrMemoLine."No.", SalesCrMemoLine.Description, SalesCrMemoLine.Quantity, SalesCrMemoLine."Unit of Measure Code",
                                SalesCrMemoLine."Unit Price", SalesCrMemoLine."Line Discount Amount", SalesCrMemoLine.Amount, SalesCrMemoLine."VAT %", SalesCrMemoLine."Amount Including VAT");
                        until SalesCrMemoLine.Next() = 0;
                end;
        end;
    end;

    local procedure AddDocumentLine(var PreviewLine: Record "I2I E-Inv. Preview Line"; LineErrors: Dictionary of [Integer, Text]; BCLineNo: Integer; No: Code[20]; Description: Text; Quantity: Decimal; UoMCode: Code[10]; UnitPrice: Decimal; LineDiscountAmount: Decimal; Amount: Decimal; VATPercent: Decimal; AmountIncludingVAT: Decimal)
    var
        LastLine: Record "I2I E-Inv. Preview Line";
        DiscountPerUnit: Decimal;
    begin
        LastLine.Copy(PreviewLine, true);
        LastLine.SetRange(Kind, LastLine.Kind::Line);
        PreviewLine.Init();
        PreviewLine.Kind := PreviewLine.Kind::Line;
        PreviewLine."Line No." := LastLine.Count() + 1;
        PreviewLine."BC Line No." := BCLineNo;
        PreviewLine."Item Num" := Format(PreviewLine."Line No.");
        PreviewLine."Seller Item ID" := No;
        PreviewLine.Name := Fit(Description, MaxStrLen(PreviewLine.Name));
        PreviewLine.Quantity := Format(Quantity, 0, 9);
        PreviewLine."Unit of Measure" := UoMCode;
        PreviewLine."Unit Price" := Format(UnitPrice, 0, 9);
        if Quantity <> 0 then
            DiscountPerUnit := LineDiscountAmount / Quantity;
        PreviewLine."Discount per Unit" := Format(DiscountPerUnit, 0, 9);
        PreviewLine."Net Value" := Format(Amount, 0, 9);
        PreviewLine."Tax Percent" := Format(VATPercent, 0, 9);
        PreviewLine."Tax Amount" := Format(AmountIncludingVAT - Amount, 0, 9);
        PreviewLine."Gross Value" := Format(AmountIncludingVAT, 0, 9);
        SetLineErrors(PreviewLine, LineErrors);
        PreviewLine.Insert();
    end;

    local procedure SetLineErrors(var PreviewLine: Record "I2I E-Inv. Preview Line"; LineErrors: Dictionary of [Integer, Text])
    var
        ErrorText: Text;
    begin
        if PreviewLine."BC Line No." = 0 then
            exit;
        if not LineErrors.Get(PreviewLine."BC Line No.", ErrorText) then
            exit;
        PreviewLine.Errors := Fit(ErrorText, MaxStrLen(PreviewLine.Errors));
        PreviewLine."Has Errors" := true;
    end;

    local procedure CollectLineNos(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; var LineNos: List of [Integer])
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        SalesCrMemoLine: Record "Sales Cr.Memo Line";
    begin
        // same filters and order as the JSON builder
        case DocumentType of
            DocumentType::Invoice:
                begin
                    SalesInvoiceLine.SetRange("Document No.", DocumentNo);
                    SalesInvoiceLine.SetFilter(Type, '<>%1', SalesInvoiceLine.Type::" ");
                    SalesInvoiceLine.SetFilter(Quantity, '<>0');
                    if SalesInvoiceLine.FindSet() then
                        repeat
                            LineNos.Add(SalesInvoiceLine."Line No.");
                        until SalesInvoiceLine.Next() = 0;
                end;
            DocumentType::"Credit Memo":
                begin
                    SalesCrMemoLine.SetRange("Document No.", DocumentNo);
                    SalesCrMemoLine.SetFilter(Type, '<>%1', SalesCrMemoLine.Type::" ");
                    SalesCrMemoLine.SetFilter(Quantity, '<>0');
                    if SalesCrMemoLine.FindSet() then
                        repeat
                            LineNos.Add(SalesCrMemoLine."Line No.");
                        until SalesCrMemoLine.Next() = 0;
                end;
        end;
    end;

    [TryFunction]
    local procedure TryBuildJSON(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]; var JsonText: Text)
    var
        Builder: Codeunit "I2I E-Inv. JSON Builder";
    begin
        JsonText := Builder.BuildJSON(DocumentNo, DocumentType);
    end;

    local procedure GetEndpoint(Root: JsonObject; PartyPath: Text): Text
    var
        SchemeID: Text;
        EndpointID: Text;
    begin
        SchemeID := GetText(Root, PartyPath + 'UBLEndpoint.SchemeID');
        EndpointID := GetText(Root, PartyPath + 'UBLEndpoint.EndpointID');
        if SchemeID = '' then
            exit(EndpointID);
        exit(SchemeID + ':' + EndpointID);
    end;

    local procedure GetContact(Root: JsonObject; PartyPath: Text): Text
    begin
        exit(JoinNonBlank(GetText(Root, PartyPath + 'ContactName'),
            JoinNonBlank(GetText(Root, PartyPath + 'ContactNumber'), GetText(Root, PartyPath + 'ContactEmail'))));
    end;

    local procedure GetDocumentStatus(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]): Enum "I2I E-Invoice Status"
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
        Status: Enum "I2I E-Invoice Status";
    begin
        case DocumentType of
            DocumentType::Invoice:
                if SalesInvoiceHeader.Get(DocumentNo) then
                    Status := SalesInvoiceHeader."I2I E-Invoice Status";
            DocumentType::"Credit Memo":
                if SalesCrMemoHeader.Get(DocumentNo) then
                    Status := SalesCrMemoHeader."I2I E-Invoice Status";
        end;
        exit(Status);
    end;

    local procedure GetLastInfiniteRejection(DocumentType: Enum "Sales Document Type"; DocumentNo: Code[20]): Text
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
    begin
        LogEntry.SetCurrentKey("I2I Entry No.");
        LogEntry.Ascending(false);
        LogEntry.SetRange("I2I Document Type", DocumentType);
        LogEntry.SetRange("I2I Document No.", DocumentNo);
        LogEntry.SetFilter("I2I Event Type", '%1|%2|%3',
            LogEntry."I2I Event Type"::"Report Received", LogEntry."I2I Event Type"::"Report Acknowledged", LogEntry."I2I Event Type"::Rejected);
        if not LogEntry.FindFirst() then
            exit('');
        if not (LogEntry."I2I Status" in [LogEntry."I2I Status"::Failed, LogEntry."I2I Status"::Error]) then
            exit('');
        exit(StrSubstNo(InfiniteRejectionLbl, LogEntry."I2I Entry No.", LogEntry."I2I Entry Date Time", LogEntry."I2I Message"));
    end;

    local procedure ReadPayload(var LogEntry: Record "I2I E-Invoice Log Entry"): Text
    var
        TempBlob: Codeunit "Temp Blob";
        TypeHelper: Codeunit "Type Helper";
        InStr: InStream;
    begin
        TempBlob.FromRecord(LogEntry, LogEntry.FieldNo("I2I Request Payload"));
        if not TempBlob.HasValue() then
            exit('');
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        exit(TypeHelper.ReadAsTextWithSeparator(InStr, TypeHelper.LFSeparator()));
    end;

    local procedure WritePayload(var PreviewHeader: Record "I2I E-Inv. Preview Header"; JsonText: Text)
    var
        OutStr: OutStream;
    begin
        PreviewHeader."JSON Payload".CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(JsonText);
    end;

    local procedure JoinErrors(Errors: List of [Text]): Text
    var
        ErrorText: Text;
        Result: Text;
    begin
        foreach ErrorText in Errors do begin
            if Result <> '' then
                Result += '; ';
            Result += ErrorText;
        end;
        exit(Result);
    end;

    local procedure JoinNonBlank(First: Text; Second: Text): Text
    begin
        if First = '' then
            exit(Second);
        if Second = '' then
            exit(First);
        exit(First + ', ' + Second);
    end;

    local procedure Fit(Value: Text; MaxLength: Integer): Text
    begin
        // the temporary fields have a fixed length; cut instead of raising an overflow error
        exit(CopyStr(Value, 1, MaxLength));
    end;

    var
        UnsupportedDocumentTypeErr: Label 'E-invoice preview is not available for document type %1.', Comment = '%1 = document type';
        FromLogLbl: Label 'Last JSON from log entry %1 (%2, %3). Choose Refresh Preview to build it from the current data.', Comment = '%1 = entry no., %2 = event type, %3 = date and time';
        BuiltNowLbl: Label 'JSON built now from the current data and logged as preview entry %1. Nothing was sent.', Comment = '%1 = entry no.';
        NoJsonLbl: Label 'No JSON could be built because the document has validation errors. Logged as preview entry %1.', Comment = '%1 = entry no.';
        PreviewBuiltMsg: Label 'Preview built. Nothing was sent to Infinite.';
        InfiniteRejectionLbl: Label 'Log entry %1 (%2): %3', Comment = '%1 = entry no., %2 = date and time, %3 = Infinite message';
        EmptyTaxCategoryErr: Label 'Tax category is empty. Infinite rejects empty elements (ibr-079).';
}
