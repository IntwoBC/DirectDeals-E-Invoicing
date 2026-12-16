page 50103 "I2I E-Invoice Preview"
{
    ApplicationArea = All;
    Caption = 'E-Invoice Preview';
    PageType = Card;
    SourceTable = "I2I E-Inv. Preview Header";
    UsageCategory = None;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;
    ModifyAllowed = false;

    layout
    {
        area(Content)
        {
            group(Preview)
            {
                Caption = 'Preview';

                field("Source Info"; Rec."Source Info") { MultiLine = true; ToolTip = 'Specifies where the JSON shown here comes from.'; }
                field("E-Invoice Status"; Rec."E-Invoice Status") { StyleExpr = StatusStyle; ToolTip = 'Specifies the current e-invoicing status of the posted document.'; }
            }
            group(Errors)
            {
                Caption = 'Errors';
                Visible = HasErrors;

                field("Validation Errors"; Rec."Validation Errors") { MultiLine = true; Style = Unfavorable; ToolTip = 'Specifies the problems found when the document was checked just now. Errors that belong to a line are also shown on that line below.'; }
                field("Infinite Message"; Rec."Infinite Message") { MultiLine = true; Style = Unfavorable; ToolTip = 'Specifies the last rejection Infinite sent for this document.'; }
            }
            group(InvoiceDetails)
            {
                Caption = 'Invoice Details';

                field("Invoice Number"; Rec."Invoice Number") { Caption = 'Invoice Number (InvoiceNumber)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."No." | JSON: InvoiceHeader.InvoiceNumber | Data Type: string'; }
                field("Government Document No."; Rec."Government Document No.") { Caption = 'Government Document No. (GovernmentDocumentNumber)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header.SystemId (lower case, no braces) | JSON: InvoiceHeader.GovernmentDocumentNumber | Data Type: string (GUID)'; }
                field("Transaction Type"; Rec."Transaction Type") { Caption = 'Transaction Type (TransactionType)'; ToolTip = 'Source Field: fixed in code: 00000000 | JSON: InvoiceHeader.TransactionType | Data Type: string'; }
                field("Invoice Purpose"; Rec."Invoice Purpose") { Caption = 'Invoice Purpose (InvoicePurposeCoded)'; ToolTip = 'Source Field: fixed in code: O for invoices, C for credit memos | JSON: InvoiceHeader.InvoicePurposeCoded | Data Type: string'; }
                field("Issue Date"; Rec."Issue Date") { Caption = 'Issue Date (InvoiceIssueDate)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Posting Date" + time of SystemCreatedAt in UAE time (UTC+4) | JSON: InvoiceHeader.InvoiceIssueDate | Data Type: string (yyyy-mm-ddThh:mm:ss)'; }
                field("Due Date"; Rec."Due Date") { Caption = 'Due Date (InvoiceDueDate)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Due Date" | JSON: InvoiceHeader.InvoiceDueDate | Data Type: string (yyyy-mm-dd)'; }
                field(Currency; Rec.Currency) { Caption = 'Currency (InvoiceCurrencyCoded)'; ToolTip = 'Source Field: Currency."ISO Code" of Sales Inv./Cr.Memo Header."Currency Code"; General Ledger Setup."LCY Code" when blank | JSON: InvoiceHeader.InvoiceCurrencyCoded | Data Type: string'; }
                field("Tax Currency"; Rec."Tax Currency") { Caption = 'Tax Currency (TaxCurrencyCoded)'; ToolTip = 'Source Field: General Ledger Setup."LCY Code" (foreign-currency documents only) | JSON: InvoiceHeader.TaxCurrencyCoded | Data Type: string'; }
                field("Exchange Rate"; Rec."Exchange Rate") { Caption = 'Exchange Rate (TaxExchangeRate.CalculationRate)'; ToolTip = 'Source Field: 1 / Sales Inv./Cr.Memo Header."Currency Factor" (foreign-currency documents only) | JSON: InvoiceHeader.TaxExchangeRate.CalculationRate | Data Type: number'; }
                field("Customer Reference"; Rec."Customer Reference") { Caption = 'Customer Reference (InvIdInCustomerSys)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Your Reference" | JSON: InvoiceHeader.InvIdInCustomerSys | Data Type: string'; }
                field("Preceding Invoice No."; Rec."Preceding Invoice No.") { Caption = 'Preceding Invoice No. (PrecedingInvoiceNumber)'; Visible = IsCreditMemo; ToolTip = 'Source Field: Sales Invoice Header."No." of the credit memo''s "Applies-to Doc. No." | JSON: InvoiceHeader.PrecedingInvoiceReference.PrecedingInvoiceNumber | Data Type: string'; }
                field("Preceding Invoice Date"; Rec."Preceding Invoice Date") { Caption = 'Preceding Invoice Date (PrecedingInvoiceIssueDate)'; Visible = IsCreditMemo; ToolTip = 'Source Field: Sales Invoice Header."Posting Date" of the applied invoice | JSON: InvoiceHeader.PrecedingInvoiceReference.PrecedingInvoiceIssueDate | Data Type: string (yyyy-mm-dd)'; }
                field("Credit Note Reason"; Rec."Credit Note Reason") { Caption = 'Credit Note Reason (CreditNoteReasonCode)'; Visible = IsCreditMemo; ToolTip = 'Source Field: fixed in code: DL8.61.1.E | JSON: InvoiceHeader.CreditNoteReasonCode | Data Type: string'; }
            }
            group(PaymentDetails)
            {
                Caption = 'Payment Details';

                field("Payment Means Code"; Rec."Payment Means Code") { Caption = 'Payment Means Code (PaymentMethod.Code)'; ToolTip = 'Source Field: Payment Method."Payment Means Code" of Sales Inv./Cr.Memo Header."Payment Method Code", else Customer."Payment Method Code" | JSON: InvoiceHeader.PaymentMethod.Code | Data Type: string'; }
                field("Payment Method"; Rec."Payment Method") { Caption = 'Payment Method (PaymentMethod.Description)'; ToolTip = 'Source Field: Payment Method.Description | JSON: InvoiceHeader.PaymentMethod.Description | Data Type: string'; }
                field("Payment Terms"; Rec."Payment Terms") { Caption = 'Payment Terms (PaymentTermsNote)'; ToolTip = 'Source Field: Payment Terms.Description of Sales Inv./Cr.Memo Header."Payment Terms Code" | JSON: InvoiceHeader.PaymentTermsNote | Data Type: string'; }
                field(IBAN; Rec.IBAN) { Caption = 'IBAN (PayeeFinancialAccount.AccountID)'; ToolTip = 'Source Field: Bank Account.IBAN of Sales Inv./Cr.Memo Header."Company Bank Account Code", else Company Information.IBAN | JSON: InvoiceHeader.PayeeFinancialAccount.AccountID | Data Type: string'; }
                field("Account Name"; Rec."Account Name") { Caption = 'Account Name (PayeeFinancialAccount.AccountName)'; ToolTip = 'Source Field: Bank Account.Name, else Company Information.Name | JSON: InvoiceHeader.PayeeFinancialAccount.AccountName | Data Type: string'; }
                field(SWIFT; Rec.SWIFT) { Caption = 'SWIFT (PayeeFinancialAccount.BranchID)'; ToolTip = 'Source Field: Bank Account."SWIFT Code", else Company Information."SWIFT Code" | JSON: InvoiceHeader.PayeeFinancialAccount.BranchID | Data Type: string'; }
            }
            group(SellerParty)
            {
                Caption = 'Seller Party';

                field("Seller TRN"; Rec."Seller TRN") { Caption = 'TRN (TaxID)'; ToolTip = 'Source Field: Company Information."VAT Registration No." (spaces and dashes removed) | JSON: InvoiceParty.SellerParty.TaxID | Data Type: string (15 digits)'; }
                field("Seller Endpoint"; Rec."Seller Endpoint") { Caption = 'Peppol Endpoint (UBLEndpoint)'; ToolTip = 'Source Field: 0235 + first 10 digits of Company Information."VAT Registration No." | JSON: InvoiceParty.SellerParty.UBLEndpoint.SchemeID / EndpointID | Data Type: string'; }
                field("Seller Registered Name"; Rec."Seller Registered Name") { Caption = 'Registered Name (RegisteredName)'; ToolTip = 'Source Field: Company Information.Name | JSON: InvoiceParty.SellerParty.RegisteredName | Data Type: string'; }
                field("Seller Name"; Rec."Seller Name") { Caption = 'Name (Name)'; ToolTip = 'Source Field: Company Information."Name 2" | JSON: InvoiceParty.SellerParty.Name | Data Type: string'; }
                field("Seller Street"; Rec."Seller Street") { Caption = 'Street (Street)'; ToolTip = 'Source Field: Company Information.Address + " " + "Address 2" | JSON: InvoiceParty.SellerParty.Street | Data Type: string'; }
                field("Seller City"; Rec."Seller City") { Caption = 'City (City)'; ToolTip = 'Source Field: Company Information.City | JSON: InvoiceParty.SellerParty.City | Data Type: string'; }
                field("Seller Postal Code"; Rec."Seller Postal Code") { Caption = 'Postal Code (PostalCode)'; ToolTip = 'Source Field: Company Information."Post Code" | JSON: InvoiceParty.SellerParty.PostalCode | Data Type: string'; }
                field("Seller Emirate"; Rec."Seller Emirate") { Caption = 'Emirate (State)'; ToolTip = 'Source Field: Company Information.County (upper case) | JSON: InvoiceParty.SellerParty.State | Data Type: string (AUH, DXB, SHJ, AJM, UAQ, RAK, FUJ)'; }
                field("Seller Country"; Rec."Seller Country") { Caption = 'Country (Country)'; ToolTip = 'Source Field: Country/Region."ISO Code" of Company Information."Country/Region Code" | JSON: InvoiceParty.SellerParty.Country | Data Type: string'; }
                field("Seller Registration No."; Rec."Seller Registration No.") { Caption = 'Registration No. (NationalIdentificationNr)'; ToolTip = 'Source Field: Company Information."Registration No." | JSON: InvoiceParty.SellerParty.NationalIdentificationNr | Data Type: string'; }
                field("Seller Contact"; Rec."Seller Contact") { Caption = 'Contact (ContactName, ContactNumber, ContactEmail)'; ToolTip = 'Source Field: Company Information.Name / "Phone No." / "E-Mail" | JSON: InvoiceParty.SellerParty.ContactName / ContactNumber / ContactEmail | Data Type: string'; }
            }
            group(BuyerParty)
            {
                Caption = 'Buyer Party';

                field("Buyer TRN"; Rec."Buyer TRN") { Caption = 'TRN (TaxID)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."VAT Registration No.", else Customer."VAT Registration No." (spaces and dashes removed) | JSON: InvoiceParty.BuyerParty.TaxID | Data Type: string (15 digits)'; }
                field("Buyer Endpoint"; Rec."Buyer Endpoint") { Caption = 'Peppol Endpoint (UBLEndpoint)'; ToolTip = 'Source Field: 0235 + first 10 digits of the buyer TRN | JSON: InvoiceParty.BuyerParty.UBLEndpoint.SchemeID / EndpointID | Data Type: string'; }
                field("Buyer Registered Name"; Rec."Buyer Registered Name") { Caption = 'Registered Name (RegisteredName)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to Name", else Customer.Name | JSON: InvoiceParty.BuyerParty.RegisteredName | Data Type: string'; }
                field("Buyer Name"; Rec."Buyer Name") { Caption = 'Name (Name)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to Name 2", else Customer."Name 2" | JSON: InvoiceParty.BuyerParty.Name | Data Type: string'; }
                field("Buyer Street"; Rec."Buyer Street") { Caption = 'Street (Street)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to Address" + " " + "Bill-to Address 2", else Customer.Address + "Address 2" | JSON: InvoiceParty.BuyerParty.Street | Data Type: string'; }
                field("Buyer City"; Rec."Buyer City") { Caption = 'City (City)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to City", else Customer.City | JSON: InvoiceParty.BuyerParty.City | Data Type: string'; }
                field("Buyer Postal Code"; Rec."Buyer Postal Code") { Caption = 'Postal Code (PostalCode)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to Post Code", else Customer."Post Code" | JSON: InvoiceParty.BuyerParty.PostalCode | Data Type: string'; }
                field("Buyer Emirate"; Rec."Buyer Emirate") { Caption = 'Emirate (State)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to County", else Customer.County (upper case) | JSON: InvoiceParty.BuyerParty.State | Data Type: string (AUH, DXB, SHJ, AJM, UAQ, RAK, FUJ)'; }
                field("Buyer Country"; Rec."Buyer Country") { Caption = 'Country (Country)'; ToolTip = 'Source Field: Country/Region."ISO Code" of Sales Inv./Cr.Memo Header."Bill-to Country/Region Code", else Customer."Country/Region Code" | JSON: InvoiceParty.BuyerParty.Country | Data Type: string'; }
                field("Buyer Registration No."; Rec."Buyer Registration No.") { Caption = 'Registration No. (NationalIdentificationNr)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Registration Number", else Customer."Registration Number" | JSON: InvoiceParty.BuyerParty.NationalIdentificationNr | Data Type: string'; }
                field("Buyer Contact"; Rec."Buyer Contact") { Caption = 'Contact (ContactName, ContactNumber, ContactEmail)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Bill-to Contact" / "Sell-to Phone No." / "Sell-to E-Mail", else Customer | JSON: InvoiceParty.BuyerParty.ContactName / ContactNumber / ContactEmail | Data Type: string'; }
            }
            part(LinesPart; "I2I E-Inv. Preview Lines")
            {
                Caption = 'Sales Lines';
            }
            group(Totals)
            {
                Caption = 'Totals';

                field("Lines Net Value"; Rec."Lines Net Value") { Caption = 'Lines Net Value (LinesNetValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header.Amount | JSON: InvoiceSummary.LinesNetValue | Data Type: number'; }
                field("Net Value"; Rec."Net Value") { Caption = 'Net Value (NetValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header.Amount | JSON: InvoiceSummary.NetValue | Data Type: number'; }
                field("Tax Value"; Rec."Tax Value") { Caption = 'Tax Value (TaxValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Amount Including VAT" - Amount | JSON: InvoiceSummary.TaxValue | Data Type: number'; }
                field("Gross Value"; Rec."Gross Value") { Caption = 'Gross Value (GrossValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Amount Including VAT" | JSON: InvoiceSummary.GrossValue | Data Type: number'; }
                field("Amount Payable"; Rec."Amount Payable") { Caption = 'Amount Payable (AmountPayable)'; Style = Strong; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Amount Including VAT" | JSON: InvoiceSummary.AmountPayable | Data Type: number'; }
                field("Prices Incl. VAT"; Rec."Prices Incl. VAT") { Caption = 'Prices Incl. VAT (TaxIndicator)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Header."Prices Including VAT" | JSON: InvoiceSummary.TaxIndicator | Data Type: boolean'; }
            }
            part(TaxPart; "I2I E-Inv. Preview Tax")
            {
                Caption = 'Tax Summary';
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action("I2I Refresh Preview")
            {
                Caption = 'Refresh Preview';
                ToolTip = 'Build the JSON again from the current data and log it as a preview entry. Nothing is sent to Infinite.';
                Image = Refresh;

                trigger OnAction()
                begin
                    LoadData(true);
                    CurrPage.Update(false);
                end;
            }
            action("I2I View JSON")
            {
                Caption = 'View JSON';
                ToolTip = 'Show the JSON behind this preview.';
                Image = View;
                Enabled = HasJson;

                trigger OnAction()
                begin
                    ShowJson();
                end;
            }
            action("I2I Preview Log Entries")
            {
                Caption = 'E-Invoice Log Entries';
                ToolTip = 'View all e-invoicing log entries of this document, including preview entries.';
                Image = Log;

                trigger OnAction()
                var
                    LogEntry: Record "I2I E-Invoice Log Entry";
                begin
                    LogEntry.SetRange("I2I Document Type", DocumentType);
                    LogEntry.SetRange("I2I Document No.", DocumentNo);
                    Page.Run(Page::"I2I E-Invoice Log Entires", LogEntry);
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Process';

                actionref(RefreshPreview_Promoted; "I2I Refresh Preview") { }
                actionref(ViewJSON_Promoted; "I2I View JSON") { }
                actionref(PreviewLogEntries_Promoted; "I2I Preview Log Entries") { }
            }
        }
    }

    var
        PreviewMgt: Codeunit "I2I E-Inv. Preview Mgt.";
        DocumentType: Enum "Sales Document Type";
        DocumentNo: Code[20];
        StatusStyle: Text;
        HasErrors: Boolean;
        HasJson: Boolean;
        IsCreditMemo: Boolean;
        PageCaptionLbl: Label 'E-Invoice Preview - %1 %2', Comment = '%1 = document type, %2 = document number';
        JsonTitleLbl: Label 'Preview JSON - %1', Comment = '%1 = document number';
        DocumentNotSetErr: Label 'Open the E-Invoice Preview from a posted sales invoice or credit memo.';

    trigger OnOpenPage()
    begin
        if DocumentNo = '' then
            Error(DocumentNotSetErr);
        CurrPage.Caption := StrSubstNo(PageCaptionLbl, DocumentType, DocumentNo);
        LoadData(false);
    end;

    trigger OnAfterGetRecord()
    begin
        HasErrors := Rec."Has Errors";
        HasJson := Rec."Has JSON";
        case Rec."E-Invoice Status" of
            Rec."E-Invoice Status"::Processed:
                StatusStyle := 'Favorable';
            Rec."E-Invoice Status"::Failed, Rec."E-Invoice Status"::Error:
                StatusStyle := 'Unfavorable';
            Rec."E-Invoice Status"::"In Progress":
                StatusStyle := 'StandardAccent';
            else
                StatusStyle := 'Standard';
        end;
    end;

    procedure SetDocument(NewDocumentType: Enum "Sales Document Type"; NewDocumentNo: Code[20])
    begin
        DocumentType := NewDocumentType;
        DocumentNo := NewDocumentNo;
        IsCreditMemo := DocumentType = DocumentType::"Credit Memo";
    end;

    local procedure LoadData(ForceRefresh: Boolean)
    var
        PreviewLine: Record "I2I E-Inv. Preview Line";
    begin
        // Rec is the page's own temporary header; the lines are handed to the two parts
        PreviewMgt.LoadPreview(DocumentType, DocumentNo, ForceRefresh, Rec, PreviewLine);
        if Rec.FindFirst() then;
        CurrPage.LinesPart.Page.SetLines(PreviewLine);
        CurrPage.TaxPart.Page.SetLines(PreviewLine);
    end;

    local procedure ShowJson()
    var
        TempBlob: Codeunit "Temp Blob";
        TypeHelper: Codeunit "Type Helper";
        PayloadViewer: Page "I2I E-Invoice Payload Viewer";
        InStr: InStream;
    begin
        TempBlob.FromRecord(Rec, Rec.FieldNo("JSON Payload"));
        if not TempBlob.HasValue() then
            exit;
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        PayloadViewer.SetContent(StrSubstNo(JsonTitleLbl, DocumentNo), TypeHelper.ReadAsTextWithSeparator(InStr, TypeHelper.LFSeparator()), StrSubstNo('%1-preview.json', DocumentNo));
        PayloadViewer.RunModal();
    end;
}
