codeunit 50150 "I2I E-Inv. JSON Builder"
{
    // Validates and builds JSON for posted invoices and credit memos.
    // Unsupported document types return an empty string.
    trigger OnRun()
    begin
    end;

    procedure BuildJSON(DocumentNo: Code[20]; DocumentType: Enum "Sales Document Type"): Text
    begin
        case DocumentType of
            DocumentType::"Credit Memo":
                exit(BuildCrMemoJSON(DocumentNo));
            DocumentType::Invoice:
                exit(BuildInvoiceJSON(DocumentNo));
            else
                exit('');
        end;
    end;

    procedure BuildInvoiceJSON(DocumentNo: Code[20]): Text
    var
        Errors: List of [Text];
        Validator: Codeunit "I2I E-Invoice Validator";
        BankAccount: Record "Bank Account";
        BillToCustomer: Record Customer;
        CompanyInformation: Record "Company Information";
        Currency: Record Currency;
        GLSetup: Record "General Ledger Setup";
        Item: Record Item;
        PaymentMethod: Record "Payment Method";
        PaymentTerms: Record "Payment Terms";
        SellToCustomer: Record Customer;
        VATPostingSetup: Record "VAT Posting Setup";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesInvoiceLine: Record "Sales Invoice Line";
        UnitofMeasure: Record "Unit of Measure";
        VATAmountLine: Record "VAT Amount Line" temporary;
        IsForeignBuyer: Boolean;
        IsExport: Boolean;
        IsGoodsLine: Boolean;
        LineUoMCode: Code[10];
        LinesArray: JsonArray;
        SubArray: JsonArray;
        AllowancesObject: JsonObject;
        InvoiceDetailObject: JsonObject;
        InvoiceHeaderObj: JsonObject;
        InvoiceObject: JsonObject;
        ItemObject: JsonObject;
        MainObject: JsonObject;
        PartyBuyerObject: JsonObject;
        DeliveryObject: JsonObject;
        DeliveryLocationObject: JsonObject;
        PartyObject: JsonObject;
        PartySellerObject: JsonObject;
        PaymentMethodObject: JsonObject;
        SubObject: JsonObject;
        SummaryObject: JsonObject;
        TaxObject: JsonObject;
        InvoiceIssueDate: Text[100];
        CurrencyISO: Code[10];
        BuyerCountryISO: Code[10];
        DeliveryCountryISO: Code[10];
        DeliveryCountryRegionCode: Code[10];
        DeliveryStreet: Text;
        DeliveryCity: Text;
        DeliveryCounty: Text[100];
        DeliveryPostCode: Text;
        SellerCountryISO: Code[10];
        BuyerTRN: Text;
        PaymentMethodCode: Code[10];
        BuyerRegisteredName: Text;
        BuyerName: Text;
        BuyerRegistrationNumber: Text;
        BuyerAddress: Text;
        BuyerAddress2: Text;
        BuyerCity: Text;
        BuyerPostCode: Text;
        BuyerState: Text;
        BuyerCountryRegionCode: Code[10];
        TaxCategoryCode: Code[10];
        VATClauseCode: Code[20];
        BuyerContactName: Text;
        BuyerPhone: Text;
        BuyerEmail: Text;
        JSONText: Text;
    begin
        if not Validator.ValidateInvoice(DocumentNo, Errors) then
            Error(JSONValidationFailedErr, Validator.FormatValidationErrors(Errors));

        SalesInvoiceHeader.Get(DocumentNo);
        SalesInvoiceHeader.CalcFields("Amount Including VAT", Amount);
        GLSetup.Get();
        CompanyInformation.Get();
        if SalesInvoiceHeader."Bill-to Customer No." <> '' then
            BillToCustomer.Get(SalesInvoiceHeader."Bill-to Customer No.");
        if SalesInvoiceHeader."Sell-to Customer No." <> '' then
            SellToCustomer.Get(SalesInvoiceHeader."Sell-to Customer No.");
        BuyerTRN := Validator.GetBuyerTRN(SalesInvoiceHeader."VAT Registration No.", SalesInvoiceHeader."Bill-to Customer No.");
        BuyerRegisteredName := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Name", BillToCustomer.Name);
        BuyerName := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Name 2", BillToCustomer."Name 2");
        BuyerRegistrationNumber := Validator.GetBuyerValue(SalesInvoiceHeader."Registration Number", BillToCustomer."Registration Number");
        BuyerAddress := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Address", BillToCustomer.Address);
        BuyerAddress2 := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Address 2", BillToCustomer."Address 2");
        BuyerCity := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to City", BillToCustomer.City);
        BuyerPostCode := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Post Code", BillToCustomer."Post Code");
        BuyerCountryRegionCode := Validator.GetBuyerCountryCode(SalesInvoiceHeader."Bill-to Country/Region Code", BillToCustomer."Country/Region Code");
        BuyerState := Validator.GetBuyerCounty(SalesInvoiceHeader."Bill-to County", BillToCustomer.County, BuyerCountryRegionCode);
        Validator.ClassifySalesDocument(BuyerCountryRegionCode, SalesInvoiceHeader."Amount Including VAT" - SalesInvoiceHeader.Amount, IsForeignBuyer, IsExport);
        BuyerContactName := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Contact", BillToCustomer.Contact);
        BuyerPhone := Validator.GetBuyerValue(SalesInvoiceHeader."Sell-to Phone No.", SellToCustomer."Phone No.");
        BuyerEmail := Validator.GetBuyerValue(SalesInvoiceHeader."Sell-to E-Mail", SellToCustomer."E-Mail");
        InvoiceIssueDate := FormatInvoiceIssueDate(SalesInvoiceHeader."Posting Date", SalesInvoiceHeader.SystemCreatedAt);
        BuyerCountryISO := GetCountryISOCode(SalesInvoiceHeader."No.", 'Buyer', BuyerCountryRegionCode);
        if (BuyerCountryISO <> 'AE') and not IsForeignBuyer then
            Error('Invoice %1: Bill-to Country/Region Code "%2" resolves to ISO Code "%3" but was not classified as a foreign buyer.', SalesInvoiceHeader."No.", BuyerCountryRegionCode, BuyerCountryISO);

        InvoiceHeaderObj.Add('InvoiceNumber', SalesInvoiceHeader."No.");
        InvoiceHeaderObj.Add('GovernmentDocumentNumber', LowerCase(DelChr(Format(SalesInvoiceHeader.SystemId), '=', '{}')));
        if IsExport then
            InvoiceHeaderObj.Add('TransactionType', '00000001')
        else
            InvoiceHeaderObj.Add('TransactionType', '00000000');
        InvoiceHeaderObj.Add('InvoicePurposeCoded', 'O');
        InvoiceHeaderObj.Add('InvoiceIssueDate', InvoiceIssueDate);
        if SalesInvoiceHeader."Due Date" <> 0D then
            InvoiceHeaderObj.Add('InvoiceDueDate', Format(SalesInvoiceHeader."Due Date", 0, '<Year4>-<Month,2>-<Day,2>'));

        if SalesInvoiceHeader."Currency Code" <> '' then begin
            if not Currency.Get(SalesInvoiceHeader."Currency Code") then
                Error('Invoice %1: Currency Code "%2" does not reference an existing Currency record.', SalesInvoiceHeader."No.", SalesInvoiceHeader."Currency Code");
            if Currency."ISO Code" = '' then
                Error('Invoice %1: Currency ISO Code is blank for Currency Code "%2".', SalesInvoiceHeader."No.", SalesInvoiceHeader."Currency Code");
            CurrencyISO := Currency."ISO Code";
        end else
            CurrencyISO := GLSetup."LCY Code";
        InvoiceHeaderObj.Add('InvoiceCurrencyCoded', CurrencyISO);

        if SalesInvoiceHeader."Your Reference" <> '' then
            InvoiceHeaderObj.Add('InvIdInCustomerSys', SalesInvoiceHeader."Your Reference");

        // payment terms: the document's when it exists, else the bill-to customer's
        if not PaymentTerms.Get(SalesInvoiceHeader."Payment Terms Code") then
            if not PaymentTerms.Get(BillToCustomer."Payment Terms Code") then
                Clear(PaymentTerms);
        if PaymentTerms.Code <> '' then
            AddTextIfNotBlank(InvoiceHeaderObj, 'PaymentTermsNote', PaymentTerms.Description);

        // PINT AE ibr-191-ae: invoices must carry a payment means code (UNCL4461, e.g. 30 = credit transfer)
        // same fallback as the validator: document first, then the bill-to customer
        PaymentMethodCode := Validator.GetPaymentMethodCode(SalesInvoiceHeader."Payment Method Code", SalesInvoiceHeader."Bill-to Customer No.");
        if not PaymentMethod.Get(PaymentMethodCode) then
            Error('Invoice %1: Payment Method Code "%2" does not reference an existing Payment Method.', SalesInvoiceHeader."No.", PaymentMethodCode);
        if PaymentMethod."Payment Means Code" = '' then
            Error('Invoice %1: Payment Means Code is blank for Payment Method Code "%2".', SalesInvoiceHeader."No.", PaymentMethodCode);
        PaymentMethodObject.Add('Code', PaymentMethod."Payment Means Code");
        AddTextIfNotBlank(PaymentMethodObject, 'Description', PaymentMethod.Description);
        InvoiceHeaderObj.Add('PaymentMethod', PaymentMethodObject);

        Clear(SubObject);
        if SalesInvoiceHeader."Currency Code" <> '' then begin
            InvoiceHeaderObj.Add('TaxCurrencyCoded', GLSetup."LCY Code");
            if SalesInvoiceHeader."Currency Factor" <> 0 then begin
                Clear(SubObject);
                SubObject.Add('CalculationRate', 1 / SalesInvoiceHeader."Currency Factor");
                InvoiceHeaderObj.Add('TaxExchangeRate', SubObject);
            end else
                Error('Invoice %1: Currency Factor is zero for Currency Code "%2".', SalesInvoiceHeader."No.", SalesInvoiceHeader."Currency Code");
        end;

        Clear(SubObject);
        if SalesInvoiceHeader."Company Bank Account Code" <> '' then begin
            if not BankAccount.Get(SalesInvoiceHeader."Company Bank Account Code") then
                Error('Invoice %1: Company Bank Account Code "%2" does not reference an existing Bank Account.', SalesInvoiceHeader."No.", SalesInvoiceHeader."Company Bank Account Code");
            if BankAccount.IBAN <> '' then
                AddTextIfNotBlank(SubObject, 'AccountID', BankAccount.IBAN)
            else
                AddTextIfNotBlank(SubObject, 'AccountID', CompanyInformation.IBAN);
            AddTextIfNotBlank(SubObject, 'AccountName', BankAccount.Name);
            AddTextIfNotBlank(SubObject, 'BranchID', BankAccount."SWIFT Code");
        end else begin
            AddTextIfNotBlank(SubObject, 'AccountID', CompanyInformation.IBAN);
            AddTextIfNotBlank(SubObject, 'AccountName', CompanyInformation.Name);
            AddTextIfNotBlank(SubObject, 'BranchID', CompanyInformation."SWIFT Code");
        end;
        // without an account number the UBL gets an empty element (PINT AE ibr-079)
        if SubObject.Contains('AccountID') then
            InvoiceHeaderObj.Add('PayeeFinancialAccount', SubObject);
        if (PaymentMethod."Payment Means Code" = '30') and not SubObject.Contains('AccountID') then
            Error('Invoice %1: Payment Means Code 30 (credit transfer) requires an IBAN. Populate the selected Company Bank Account IBAN or Company Information IBAN.', SalesInvoiceHeader."No.");
        Clear(SubObject);

        PartySellerObject.Add('TaxID', GetCleanTRN(SalesInvoiceHeader."No.", 'Seller', CompanyInformation."VAT Registration No."));
        SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesInvoiceHeader."No.", 'Seller', CompanyInformation."VAT Registration No."), 1, 10));
        SubObject.Add('SchemeID', '0235');
        PartySellerObject.Add('UBLEndpoint', SubObject);
        AddTextIfNotBlank(PartySellerObject, 'RegisteredName', CompanyInformation.Name);
        AddTextIfNotBlank(PartySellerObject, 'Name', CompanyInformation."Name 2");
        AddTextIfNotBlank(PartySellerObject, 'NationalIdentificationNr', CompanyInformation."Registration No.");
        AddTextIfNotBlank(PartySellerObject, 'Street', CompanyInformation.Address + ' ' + CompanyInformation."Address 2");
        AddTextIfNotBlank(PartySellerObject, 'City', CompanyInformation.City);
        AddTextIfNotBlank(PartySellerObject, 'PostalCode', CompanyInformation."Post Code");
        AddTextIfNotBlank(PartySellerObject, 'State', NormalizeEmirateCode(CompanyInformation.County));
        SellerCountryISO := GetCountryISOCode(SalesInvoiceHeader."No.", 'Seller', CompanyInformation."Country/Region Code");
        if SellerCountryISO <> 'AE' then
            Error('Invoice %1: Company Information Country/Region Code "%2" has ISO Code "%3"; expected AE.', SalesInvoiceHeader."No.", CompanyInformation."Country/Region Code", SellerCountryISO);
        PartySellerObject.Add('Country', SellerCountryISO);
        CheckEmirate(SalesInvoiceHeader."No.", 'Seller', SellerCountryISO, CompanyInformation.County);
        AddTextIfNotBlank(PartySellerObject, 'ContactName', CompanyInformation.Name);
        AddTextIfNotBlank(PartySellerObject, 'ContactNumber', CompanyInformation."Phone No.");
        AddTextIfNotBlank(PartySellerObject, 'ContactEmail', CompanyInformation."E-Mail");
        PartyObject.Add('SellerParty', PartySellerObject);

        Clear(SubObject);
        if Validator.IsValidUAETrn(BuyerTRN) then begin
            PartyBuyerObject.Add('TaxID', GetCleanTRN(SalesInvoiceHeader."No.", 'Buyer', BuyerTRN));
            SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesInvoiceHeader."No.", 'Buyer', BuyerTRN), 1, 10));
            SubObject.Add('SchemeID', '0235');
            PartyBuyerObject.Add('UBLEndpoint', SubObject);
        end else
            if not IsForeignBuyer then
                Error('Invoice %1: Buyer VAT Registration No. "%2" is not a valid UAE TRN; it must contain 15 digits, start with 1, and end with 03.', SalesInvoiceHeader."No.", BuyerTRN);
        AddTextIfNotBlank(PartyBuyerObject, 'RegisteredName', BuyerRegisteredName);
        AddTextIfNotBlank(PartyBuyerObject, 'Name', BuyerName);
        AddTextIfNotBlank(PartyBuyerObject, 'NationalIdentificationNr', BuyerRegistrationNumber);
        AddTextIfNotBlank(PartyBuyerObject, 'Street', BuyerAddress + ' ' + BuyerAddress2);
        AddTextIfNotBlank(PartyBuyerObject, 'City', BuyerCity);
        AddTextIfNotBlank(PartyBuyerObject, 'PostalCode', BuyerPostCode);
        // UAE buyer: emirate code; non-UAE buyer: the City is sent as the country subdivision
        if BuyerCountryISO = 'AE' then
            AddTextIfNotBlank(PartyBuyerObject, 'State', NormalizeEmirateCode(BuyerState))
        else
            AddTextIfNotBlank(PartyBuyerObject, 'State', BuyerCity);
        PartyBuyerObject.Add('Country', BuyerCountryISO);
        CheckEmirate(SalesInvoiceHeader."No.", 'Buyer', BuyerCountryISO, BuyerState);
        AddTextIfNotBlank(PartyBuyerObject, 'ContactName', BuyerContactName);
        AddTextIfNotBlank(PartyBuyerObject, 'ContactNumber', BuyerPhone);
        AddTextIfNotBlank(PartyBuyerObject, 'ContactEmail', BuyerEmail);
        PartyObject.Add('BuyerParty', PartyBuyerObject);

        if IsExport then begin
            Validator.GetInvoiceDeliveryInformation(SalesInvoiceHeader, DeliveryStreet, DeliveryCity, DeliveryCounty, DeliveryCountryRegionCode, DeliveryPostCode);
            DeliveryCountryISO := GetCountryISOCode(SalesInvoiceHeader."No.", 'Delivery', DeliveryCountryRegionCode);
            if DeliveryCountryISO <> 'AE' then begin
                DeliveryLocationObject.Add('Street', DeliveryStreet);
                DeliveryLocationObject.Add('City', DeliveryCity);
                DeliveryLocationObject.Add('State', DeliveryCounty);
                DeliveryLocationObject.Add('Country', DeliveryCountryISO);
                AddTextIfNotBlank(DeliveryLocationObject, 'PostalCode', DeliveryPostCode);
                DeliveryObject.Add('DeliveryLocation', DeliveryLocationObject);
                InvoiceHeaderObj.Add('Delivery', DeliveryObject);
            end;
        end;

        SalesInvoiceLine.SetRange("Document No.", SalesInvoiceHeader."No.");
        SalesInvoiceLine.SetFilter(Type, '<>%1', SalesInvoiceLine.Type::" ");
        SalesInvoiceLine.SetFilter(Quantity, '<>0');
        if SalesInvoiceLine.FindSet() then begin
            repeat
                Clear(ItemObject);
                Clear(SubArray);
                Clear(SubObject);
                Clear(AllowancesObject);
                // goods: Item lines, and Sales Product G/L lines whose Description 2 is an item; else service
                IsGoodsLine := Validator.GetGoodsItem(SalesInvoiceLine.Type, SalesInvoiceLine."No.", SalesInvoiceLine."Description 2", Item);
                if IsGoodsLine and (SalesInvoiceLine.Type = SalesInvoiceLine.Type::"G/L Account") then
                    LineUoMCode := Validator.GetItemUoMCode(Item)
                else
                    LineUoMCode := SalesInvoiceLine."Unit of Measure Code";
                ItemObject.Add('ItemNum', SalesInvoiceLine."Line No." div 10000);
                ItemObject.Add('Name', SalesInvoiceLine.Description);
                ItemObject.Add('QuantityValue', SalesInvoiceLine.Quantity);
                if (not IsGoodsLine) and (SalesInvoiceLine.Type = SalesInvoiceLine.Type::"G/L Account") and (LineUoMCode = '') then
                    ItemObject.Add('UnitOfMeasure', 'C62')
                else begin
                    if not UnitofMeasure.Get(LineUoMCode) then
                        Error('Invoice %1, line %2: Unit of Measure Code "%3" does not exist.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", LineUoMCode);
                    if UnitofMeasure."International Standard Code" = '' then
                        Error('Invoice %1, line %2: International Standard Code is blank for Unit of Measure Code "%3".', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", LineUoMCode);
                    ItemObject.Add('UnitOfMeasure', UnitofMeasure."International Standard Code");
                end;
                ItemObject.Add('UnitPriceValue', SalesInvoiceLine."Unit Price" - SalesInvoiceLine."Line Discount Amount" / SalesInvoiceLine.Quantity);
                ItemObject.Add('MonetaryUnitOfMeasureBase', 1);
                ItemObject.Add('MonetaryNetValue', SalesInvoiceLine."Line Amount");
                ItemObject.Add('MonetaryGrossValue', SalesInvoiceLine."Amount Including VAT");
                ItemObject.Add('TaxAmount', SalesInvoiceLine."Amount Including VAT" - SalesInvoiceLine."Line Amount");
                if not VATPostingSetup.Get(SalesInvoiceLine."VAT Bus. Posting Group", SalesInvoiceLine."VAT Prod. Posting Group") then
                    Error('Invoice %1, line %2: VAT Posting Setup is missing for VAT Bus. Posting Group "%3" and VAT Prod. Posting Group "%4".', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", SalesInvoiceLine."VAT Bus. Posting Group", SalesInvoiceLine."VAT Prod. Posting Group");
                CheckJSONVATPostingSetup('Sales Invoice', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", SalesInvoiceLine."VAT %", VATPostingSetup);
                if SalesInvoiceLine."VAT %" > 0 then
                    TaxCategoryCode := VATPostingSetup."Tax Category"
                else begin
                    if SalesInvoiceLine."VAT %" < 0 then
                        Error('Invoice %1, line %2: VAT percentage %3 is invalid; it must be zero or greater.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", SalesInvoiceLine."VAT %");
                    TaxCategoryCode := 'Z';
                end;
                ItemObject.Add('TaxCategoryCoded', TaxCategoryCode);
                ItemObject.Add('TaxPercent', SalesInvoiceLine."VAT %");
                if SalesInvoiceLine."VAT %" = 0 then begin
                    if not Validator.TryGetConfiguredZeroVATClauseCode(IsForeignBuyer, VATClauseCode) then
                        Error('Invoice %1, line %2: VAT Clause for %3 (VAT 0) is missing or invalid in E-Invoice Setup.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", GetVATClauseCountryName(IsForeignBuyer));
                    AddTextIfNotBlank(ItemObject, 'LineExemptionReasonCode', VATClauseCode);
                end;
                if IsGoodsLine then begin
                    ItemObject.Add('ItemCategory', 'G');
                    ItemObject.Add('SellerItemID', Item."No.");
                    if DelChr(Item."Tariff No.", '=', '.') = '' then
                        Error('Invoice %1, line %2: Item "%3" has a blank Tariff No. (HS code); actual value is "%4".', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", Item."No.", Item."Tariff No.");
                    AddTextIfNotBlank(ItemObject, 'HarmonisedSystemID', DelChr(Item."Tariff No.", '=', '.'));
                end else
                    if SalesInvoiceLine.Type = SalesInvoiceLine.Type::"G/L Account" then
                        ItemObject.Add('ItemCategory', 'S')
                    else
                        Error('Invoice %1, line %2: line Type "%3" and No. "%4" are not supported; only Item and G/L Account lines can be exported.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.", Format(SalesInvoiceLine.Type), SalesInvoiceLine."No.");
                SubObject.Add('ModificationTypeCode', false);
                SubObject.Add('MonetaryNetAmountChange', SalesInvoiceLine."Line Discount Amount" / SalesInvoiceLine.Quantity);
                SubObject.Add('MonetaryNetBaseAmount', SalesInvoiceLine."Unit Price");
                SubArray.Add(SubObject);
                AllowancesObject.Add('Item', SubArray);
                ItemObject.Add('AllowancesAndCharges', AllowancesObject);
                LinesArray.Add(ItemObject);
            until SalesInvoiceLine.Next() = 0;
        end;
        InvoiceDetailObject.Add('Item', LinesArray);
        SummaryObject.Add('LinesNetValue', SalesInvoiceHeader.Amount);
        SummaryObject.Add('NetValue', SalesInvoiceHeader.Amount);
        SummaryObject.Add('TaxValue', SalesInvoiceHeader."Amount Including VAT" - SalesInvoiceHeader.Amount);
        SummaryObject.Add('GrossValue', SalesInvoiceHeader."Amount Including VAT");
        SummaryObject.Add('AmountPayable', SalesInvoiceHeader."Amount Including VAT");
        SummaryObject.Add('TaxIndicator', SalesInvoiceHeader."Prices Including VAT");
        SalesInvoiceLine.CalcVATAmountLines(SalesInvoiceHeader, VATAmountLine);
        TaxObject := BuildTaxSummary(VATAmountLine, CurrencyISO, GLSetup."LCY Code", 'Sales Invoice', SalesInvoiceHeader."No.", IsForeignBuyer);
        SummaryObject.Add('TaxSummary', TaxObject);

        InvoiceObject.Add('InvoiceHeader', InvoiceHeaderObj);
        InvoiceObject.Add('InvoiceParty', PartyObject);
        InvoiceObject.Add('InvoiceDetail', InvoiceDetailObject);
        InvoiceObject.Add('InvoiceSummary', SummaryObject);
        MainObject.Add('Invoice', InvoiceObject);
        MainObject.WriteTo(JSONText);
        exit(JSONText);
    end;

    procedure BuildCrMemoJSON(DocumentNo: Code[20]): Text
    var
        Errors: List of [Text];
        InvoiceReference: Codeunit "I2I E-Inv. Invoice Reference";
        PrecedingInvoiceNo: Code[20];
        Validator: Codeunit "I2I E-Invoice Validator";
        BankAccount: Record "Bank Account";
        BillToCustomer: Record Customer;
        CompanyInformation: Record "Company Information";
        Currency: Record Currency;
        GLSetup: Record "General Ledger Setup";
        Item: Record Item;
        PaymentTerms: Record "Payment Terms";
        SellToCustomer: Record Customer;
        VATPostingSetup: Record "VAT Posting Setup";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
        SalesCrMemoLine: Record "Sales Cr.Memo Line";
        UnitofMeasure: Record "Unit of Measure";
        VATAmountLine: Record "VAT Amount Line" temporary;
        IsForeignBuyer: Boolean;
        IsExport: Boolean;
        IsGoodsLine: Boolean;
        DeliveryObject: JsonObject;
        DeliveryLocationObject: JsonObject;
        DeliveryCountryISO: Code[10];
        DeliveryCountryRegionCode: Code[10];
        DeliveryStreet: Text;
        DeliveryCity: Text;
        DeliveryCounty: Text;
        DeliveryPostCode: Text;
        LineUoMCode: Code[10];
        LinesArray: JsonArray;
        SubArray: JsonArray;
        AllowancesObject: JsonObject;
        CrMemoDetailObject: JsonObject;
        CrMemoHeaderObj: JsonObject;
        CrMemoObject: JsonObject;
        ItemObject: JsonObject;
        MainObject: JsonObject;
        PartyBuyerObject: JsonObject;
        PartyObject: JsonObject;
        PartySellerObject: JsonObject;
        SubObject: JsonObject;
        SummaryObject: JsonObject;
        TaxObject: JsonObject;
        InvoiceIssueDate: Text[100];
        CurrencyISO: Code[10];
        BuyerCountryISO: Code[10];
        SellerCountryISO: Code[10];
        BuyerTRN: Text;
        BuyerRegisteredName: Text;
        BuyerName: Text;
        BuyerRegistrationNumber: Text;
        BuyerAddress: Text;
        BuyerAddress2: Text;
        BuyerCity: Text;
        BuyerPostCode: Text;
        BuyerState: Text;
        BuyerCountryRegionCode: Code[10];
        TaxCategoryCode: Code[10];
        VATClauseCode: Code[20];
        BuyerContactName: Text;
        BuyerPhone: Text;
        BuyerEmail: Text;
        JSONText: Text;
    begin
        if not Validator.ValidateCreditMemo(DocumentNo, Errors) then
            Error(JSONValidationFailedErr, Validator.FormatValidationErrors(Errors));

        SalesCrMemoHeader.Get(DocumentNo);
        GLSetup.Get();
        CompanyInformation.Get();
        if SalesCrMemoHeader."Bill-to Customer No." <> '' then
            BillToCustomer.Get(SalesCrMemoHeader."Bill-to Customer No.");
        if SalesCrMemoHeader."Sell-to Customer No." <> '' then
            SellToCustomer.Get(SalesCrMemoHeader."Sell-to Customer No.");
        BuyerTRN := Validator.GetBuyerTRN(SalesCrMemoHeader."VAT Registration No.", SalesCrMemoHeader."Bill-to Customer No.");
        BuyerRegisteredName := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Name", BillToCustomer.Name);
        BuyerName := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Name 2", BillToCustomer."Name 2");
        BuyerRegistrationNumber := Validator.GetBuyerValue(SalesCrMemoHeader."Registration Number", BillToCustomer."Registration Number");
        BuyerAddress := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Address", BillToCustomer.Address);
        BuyerAddress2 := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Address 2", BillToCustomer."Address 2");
        BuyerCity := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to City", BillToCustomer.City);
        BuyerPostCode := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Post Code", BillToCustomer."Post Code");
        BuyerCountryRegionCode := Validator.GetBuyerCountryCode(SalesCrMemoHeader."Bill-to Country/Region Code", BillToCustomer."Country/Region Code");
        BuyerState := Validator.GetBuyerCounty(SalesCrMemoHeader."Bill-to County", BillToCustomer.County, BuyerCountryRegionCode);
        IsForeignBuyer := Validator.IsCountryOutsideAE(BuyerCountryRegionCode);
        BuyerContactName := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Contact", BillToCustomer.Contact);
        BuyerPhone := Validator.GetBuyerValue(SalesCrMemoHeader."Sell-to Phone No.", SellToCustomer."Phone No.");
        BuyerEmail := Validator.GetBuyerValue(SalesCrMemoHeader."Sell-to E-Mail", SellToCustomer."E-Mail");
        InvoiceIssueDate := FormatInvoiceIssueDate(SalesCrMemoHeader."Posting Date", SalesCrMemoHeader.SystemCreatedAt);
        BuyerCountryISO := GetCountryISOCode(SalesCrMemoHeader."No.", 'Buyer', BuyerCountryRegionCode);
        if (BuyerCountryISO <> 'AE') and not IsForeignBuyer then
            Error('Credit memo %1: Bill-to Country/Region Code "%2" resolves to ISO Code "%3" but was not classified as a foreign buyer.', SalesCrMemoHeader."No.", BuyerCountryRegionCode, BuyerCountryISO);

        SalesCrMemoHeader.CalcFields("Amount Including VAT", Amount);
        // same export rule as invoices: foreign buyer and no VAT = export
        Validator.ClassifySalesDocument(BuyerCountryRegionCode, SalesCrMemoHeader."Amount Including VAT" - SalesCrMemoHeader.Amount, IsForeignBuyer, IsExport);
        CrMemoHeaderObj.Add('InvoiceNumber', SalesCrMemoHeader."No.");
        CrMemoHeaderObj.Add('GovernmentDocumentNumber', LowerCase(DelChr(Format(SalesCrMemoHeader.SystemId), '=', '{}')));
        if IsExport then
            CrMemoHeaderObj.Add('TransactionType', '00000001')
        else
            CrMemoHeaderObj.Add('TransactionType', '00000000');
        CrMemoHeaderObj.Add('InvoicePurposeCoded', 'C');
        CrMemoHeaderObj.Add('InvoiceIssueDate', InvoiceIssueDate);

        if SalesCrMemoHeader."Currency Code" <> '' then begin
            if not Currency.Get(SalesCrMemoHeader."Currency Code") then
                Error('Credit memo %1: Currency Code "%2" does not reference an existing Currency record.', SalesCrMemoHeader."No.", SalesCrMemoHeader."Currency Code");
            if Currency."ISO Code" = '' then
                Error('Credit memo %1: Currency ISO Code is blank for Currency Code "%2".', SalesCrMemoHeader."No.", SalesCrMemoHeader."Currency Code");
            CurrencyISO := Currency."ISO Code";
            CrMemoHeaderObj.Add('InvoiceCurrencyCoded', CurrencyISO);
            CrMemoHeaderObj.Add('TaxCurrencyCoded', GLSetup."LCY Code");
            if SalesCrMemoHeader."Currency Factor" <> 0 then begin
                Clear(SubObject);
                SubObject.Add('CalculationRate', 1 / SalesCrMemoHeader."Currency Factor");
                CrMemoHeaderObj.Add('TaxExchangeRate', SubObject);
            end else
                Error('Credit memo %1: Currency Factor is zero for Currency Code "%2".', SalesCrMemoHeader."No.", SalesCrMemoHeader."Currency Code");
        end else begin
            CurrencyISO := GLSetup."LCY Code";
            CrMemoHeaderObj.Add('InvoiceCurrencyCoded', CurrencyISO);
        end;

        // original invoice: Applies-to Doc. No., else Invoice Reference, else Sales Order Staging
        PrecedingInvoiceNo := InvoiceReference.GetPrecedingInvoiceNo(SalesCrMemoHeader);
        // if PrecedingInvoiceNo = '' then
        //     Error('Credit memo %1: no original sales invoice found (Applies-to Doc. No., Invoice Reference and Sales Order Staging are all empty).', SalesCrMemoHeader."No.");
        // if not SalesInvoiceHeader.Get(PrecedingInvoiceNo) then
        //     Error('Credit memo %1: original invoice "%2" does not exist as a posted sales invoice.', SalesCrMemoHeader."No.", PrecedingInvoiceNo);
        Clear(SubObject);
        SubObject.Add('PrecedingInvoiceNumber', SalesInvoiceHeader."No.");
        SubObject.Add('PrecedingInvoiceIssueDate', Format(SalesInvoiceHeader."Posting Date", 0, '<Year4>-<Month,2>-<Day,2>'));
        CrMemoHeaderObj.Add('PrecedingInvoiceReference', SubObject);
        if SalesCrMemoHeader."Your Reference" <> '' then
            CrMemoHeaderObj.Add('InvIdInCustomerSys', SalesCrMemoHeader."Your Reference");

        // payment terms: the document's when it exists, else the bill-to customer's
        if not PaymentTerms.Get(SalesCrMemoHeader."Payment Terms Code") then
            if not PaymentTerms.Get(BillToCustomer."Payment Terms Code") then
                Clear(PaymentTerms);
        if PaymentTerms.Code <> '' then
            AddTextIfNotBlank(CrMemoHeaderObj, 'PaymentTermsNote', PaymentTerms.Description);

        CrMemoHeaderObj.Add('CreditNoteReasonCode', 'DL8.61.1.E');

        Clear(SubObject);
        if SalesCrMemoHeader."Company Bank Account Code" <> '' then begin
            if not BankAccount.Get(SalesCrMemoHeader."Company Bank Account Code") then
                Error('Credit memo %1: Company Bank Account Code "%2" does not reference an existing Bank Account.', SalesCrMemoHeader."No.", SalesCrMemoHeader."Company Bank Account Code");
            AddTextIfNotBlank(SubObject, 'AccountID', BankAccount.IBAN);
            AddTextIfNotBlank(SubObject, 'AccountName', BankAccount.Name);
            AddTextIfNotBlank(SubObject, 'BranchID', BankAccount."SWIFT Code");
        end else begin
            AddTextIfNotBlank(SubObject, 'AccountID', CompanyInformation.IBAN);
            AddTextIfNotBlank(SubObject, 'AccountName', CompanyInformation.Name);
            AddTextIfNotBlank(SubObject, 'BranchID', CompanyInformation."SWIFT Code");
        end;
        // without an account number the UBL gets an empty element (PINT AE ibr-079)
        if SubObject.Contains('AccountID') then
            CrMemoHeaderObj.Add('PayeeFinancialAccount', SubObject);
        Clear(SubObject);

        PartySellerObject.Add('TaxID', GetCleanTRN(SalesCrMemoHeader."No.", 'Seller', CompanyInformation."VAT Registration No."));
        SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesCrMemoHeader."No.", 'Seller', CompanyInformation."VAT Registration No."), 1, 10));
        SubObject.Add('SchemeID', '0235');
        PartySellerObject.Add('UBLEndpoint', SubObject);
        AddTextIfNotBlank(PartySellerObject, 'RegisteredName', CompanyInformation.Name);
        AddTextIfNotBlank(PartySellerObject, 'Name', CompanyInformation."Name 2");
        AddTextIfNotBlank(PartySellerObject, 'NationalIdentificationNr', CompanyInformation."Registration No.");
        AddTextIfNotBlank(PartySellerObject, 'Street', CompanyInformation.Address + ' ' + CompanyInformation."Address 2");
        AddTextIfNotBlank(PartySellerObject, 'City', CompanyInformation.City);
        AddTextIfNotBlank(PartySellerObject, 'PostalCode', CompanyInformation."Post Code");
        AddTextIfNotBlank(PartySellerObject, 'State', NormalizeEmirateCode(CompanyInformation.County));
        SellerCountryISO := GetCountryISOCode(SalesCrMemoHeader."No.", 'Seller', CompanyInformation."Country/Region Code");
        if SellerCountryISO <> 'AE' then
            Error('Credit memo %1: Company Information Country/Region Code "%2" has ISO Code "%3"; expected AE.', SalesCrMemoHeader."No.", CompanyInformation."Country/Region Code", SellerCountryISO);
        PartySellerObject.Add('Country', SellerCountryISO);
        CheckEmirate(SalesCrMemoHeader."No.", 'Seller', SellerCountryISO, CompanyInformation.County);
        AddTextIfNotBlank(PartySellerObject, 'ContactName', CompanyInformation.Name);
        AddTextIfNotBlank(PartySellerObject, 'ContactNumber', CompanyInformation."Phone No.");
        AddTextIfNotBlank(PartySellerObject, 'ContactEmail', CompanyInformation."E-Mail");
        PartyObject.Add('SellerParty', PartySellerObject);

        Clear(SubObject);
        if Validator.IsValidUAETrn(BuyerTRN) then begin
            PartyBuyerObject.Add('TaxID', GetCleanTRN(SalesCrMemoHeader."No.", 'Buyer', BuyerTRN));
            SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesCrMemoHeader."No.", 'Buyer', BuyerTRN), 1, 10));
            SubObject.Add('SchemeID', '0235');
            PartyBuyerObject.Add('UBLEndpoint', SubObject);
        end else
            if not IsForeignBuyer then
                Error('Credit memo %1: Buyer VAT Registration No. "%2" is not a valid UAE TRN; it must contain 15 digits, start with 1, and end with 03.', SalesCrMemoHeader."No.", BuyerTRN);
        AddTextIfNotBlank(PartyBuyerObject, 'RegisteredName', BuyerRegisteredName);
        AddTextIfNotBlank(PartyBuyerObject, 'Name', BuyerName);
        AddTextIfNotBlank(PartyBuyerObject, 'NationalIdentificationNr', BuyerRegistrationNumber);
        AddTextIfNotBlank(PartyBuyerObject, 'Street', BuyerAddress + ' ' + BuyerAddress2);
        AddTextIfNotBlank(PartyBuyerObject, 'City', BuyerCity);
        AddTextIfNotBlank(PartyBuyerObject, 'PostalCode', BuyerPostCode);
        // UAE buyer: emirate code; non-UAE buyer: the City is sent as the country subdivision
        if BuyerCountryISO = 'AE' then
            AddTextIfNotBlank(PartyBuyerObject, 'State', NormalizeEmirateCode(BuyerState))
        else
            AddTextIfNotBlank(PartyBuyerObject, 'State', BuyerCity);
        PartyBuyerObject.Add('Country', BuyerCountryISO);
        CheckEmirate(SalesCrMemoHeader."No.", 'Buyer', BuyerCountryISO, BuyerState);
        AddTextIfNotBlank(PartyBuyerObject, 'ContactName', BuyerContactName);
        AddTextIfNotBlank(PartyBuyerObject, 'ContactNumber', BuyerPhone);
        AddTextIfNotBlank(PartyBuyerObject, 'ContactEmail', BuyerEmail);
        PartyObject.Add('BuyerParty', PartyBuyerObject);

        // exports outside the UAE need the delivery address (PINT AE ibr-152-ae), same as invoices
        if IsExport then begin
            Validator.GetCrMemoDeliveryInformation(SalesCrMemoHeader, DeliveryStreet, DeliveryCity, DeliveryCounty, DeliveryCountryRegionCode, DeliveryPostCode);
            DeliveryCountryISO := GetCountryISOCode(SalesCrMemoHeader."No.", 'Delivery', DeliveryCountryRegionCode);
            if DeliveryCountryISO <> 'AE' then begin
                DeliveryLocationObject.Add('Street', DeliveryStreet);
                DeliveryLocationObject.Add('City', DeliveryCity);
                DeliveryLocationObject.Add('State', DeliveryCounty);
                DeliveryLocationObject.Add('Country', DeliveryCountryISO);
                AddTextIfNotBlank(DeliveryLocationObject, 'PostalCode', DeliveryPostCode);
                DeliveryObject.Add('DeliveryLocation', DeliveryLocationObject);
                CrMemoHeaderObj.Add('Delivery', DeliveryObject);
            end;
        end;

        SalesCrMemoLine.SetRange("Document No.", SalesCrMemoHeader."No.");
        SalesCrMemoLine.SetFilter(Type, '<>%1', SalesCrMemoLine.Type::" ");
        SalesCrMemoLine.SetFilter(Quantity, '<>0');
        if SalesCrMemoLine.FindSet() then begin
            repeat
                Clear(ItemObject);
                Clear(SubArray);
                Clear(SubObject);
                Clear(AllowancesObject);
                // goods: Item lines, and Sales Product G/L lines whose Description 2 is an item; else service
                IsGoodsLine := Validator.GetGoodsItem(SalesCrMemoLine.Type, SalesCrMemoLine."No.", SalesCrMemoLine."Description 2", Item);
                if IsGoodsLine and (SalesCrMemoLine.Type = SalesCrMemoLine.Type::"G/L Account") then
                    LineUoMCode := Validator.GetItemUoMCode(Item)
                else
                    LineUoMCode := SalesCrMemoLine."Unit of Measure Code";
                ItemObject.Add('ItemNum', SalesCrMemoLine."Line No." div 10000);
                ItemObject.Add('Name', SalesCrMemoLine.Description);
                ItemObject.Add('QuantityValue', SalesCrMemoLine.Quantity);
                if (not IsGoodsLine) and (SalesCrMemoLine.Type = SalesCrMemoLine.Type::"G/L Account") and (LineUoMCode = '') then
                    ItemObject.Add('UnitOfMeasure', 'C62')
                else begin
                    if not UnitofMeasure.Get(LineUoMCode) then
                        Error('Credit memo %1, line %2: Unit of Measure Code "%3" does not exist.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", LineUoMCode);
                    if UnitofMeasure."International Standard Code" = '' then
                        Error('Credit memo %1, line %2: International Standard Code is blank for Unit of Measure Code "%3".', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", LineUoMCode);
                    ItemObject.Add('UnitOfMeasure', UnitofMeasure."International Standard Code");
                end;
                ItemObject.Add('UnitPriceValue', SalesCrMemoLine."Unit Price" - SalesCrMemoLine."Line Discount Amount" / SalesCrMemoLine.Quantity);
                ItemObject.Add('MonetaryUnitOfMeasureBase', 1);
                ItemObject.Add('MonetaryNetValue', SalesCrMemoLine."Line Amount");
                ItemObject.Add('MonetaryGrossValue', SalesCrMemoLine."Amount Including VAT");
                ItemObject.Add('TaxAmount', SalesCrMemoLine."Amount Including VAT" - SalesCrMemoLine."Line Amount");
                if not VATPostingSetup.Get(SalesCrMemoLine."VAT Bus. Posting Group", SalesCrMemoLine."VAT Prod. Posting Group") then
                    Error('Credit memo %1, line %2: VAT Posting Setup is missing for VAT Bus. Posting Group "%3" and VAT Prod. Posting Group "%4".', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", SalesCrMemoLine."VAT Bus. Posting Group", SalesCrMemoLine."VAT Prod. Posting Group");
                CheckJSONVATPostingSetup('Sales Credit Memo', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", SalesCrMemoLine."VAT %", VATPostingSetup);
                if SalesCrMemoLine."VAT %" > 0 then
                    TaxCategoryCode := VATPostingSetup."Tax Category"
                else begin
                    if SalesCrMemoLine."VAT %" < 0 then
                        Error('Credit memo %1, line %2: VAT percentage %3 is invalid; it must be zero or greater.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", SalesCrMemoLine."VAT %");
                    TaxCategoryCode := 'Z';
                end;
                ItemObject.Add('TaxCategoryCoded', TaxCategoryCode);
                ItemObject.Add('TaxPercent', SalesCrMemoLine."VAT %");
                if SalesCrMemoLine."VAT %" = 0 then begin
                    if not Validator.TryGetConfiguredZeroVATClauseCode(IsForeignBuyer, VATClauseCode) then
                        Error('Credit memo %1, line %2: VAT Clause for %3 (VAT 0) is missing or invalid in E-Invoice Setup.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", GetVATClauseCountryName(IsForeignBuyer));
                    AddTextIfNotBlank(ItemObject, 'LineExemptionReasonCode', VATClauseCode);
                end;
                if IsGoodsLine then begin
                    ItemObject.Add('ItemCategory', 'G');
                    ItemObject.Add('SellerItemID', Item."No.");
                    if DelChr(Item."Tariff No.", '=', '.') = '' then
                        Error('Credit memo %1, line %2: Item "%3" has a blank Tariff No. (HS code); actual value is "%4".', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", Item."No.", Item."Tariff No.");
                    AddTextIfNotBlank(ItemObject, 'HarmonisedSystemID', DelChr(Item."Tariff No.", '=', '.'));
                end else
                    if SalesCrMemoLine.Type = SalesCrMemoLine.Type::"G/L Account" then
                        ItemObject.Add('ItemCategory', 'S')
                    else
                        Error('Credit memo %1, line %2: line Type "%3" and No. "%4" are not supported; only Item and G/L Account lines can be exported.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.", Format(SalesCrMemoLine.Type), SalesCrMemoLine."No.");
                SubObject.Add('ModificationTypeCode', false);
                SubObject.Add('MonetaryNetAmountChange', SalesCrMemoLine."Line Discount Amount" / SalesCrMemoLine.Quantity);
                SubObject.Add('MonetaryNetBaseAmount', SalesCrMemoLine."Unit Price");
                SubArray.Add(SubObject);
                AllowancesObject.Add('Item', SubArray);
                ItemObject.Add('AllowancesAndCharges', AllowancesObject);
                LinesArray.Add(ItemObject);
            until SalesCrMemoLine.Next() = 0;
        end;
        CrMemoDetailObject.Add('Item', LinesArray);
        SummaryObject.Add('LinesNetValue', SalesCrMemoHeader.Amount);
        SummaryObject.Add('NetValue', SalesCrMemoHeader.Amount);
        SummaryObject.Add('TaxValue', SalesCrMemoHeader."Amount Including VAT" - SalesCrMemoHeader.Amount);
        SummaryObject.Add('GrossValue', SalesCrMemoHeader."Amount Including VAT");
        SummaryObject.Add('AmountPayable', SalesCrMemoHeader."Amount Including VAT");
        SummaryObject.Add('TaxIndicator', SalesCrMemoHeader."Prices Including VAT");
        SalesCrMemoLine.CalcVATAmountLines(SalesCrMemoHeader, VATAmountLine);
        TaxObject := BuildTaxSummary(VATAmountLine, CurrencyISO, GLSetup."LCY Code", 'Sales Credit Memo', SalesCrMemoHeader."No.", IsForeignBuyer);
        SummaryObject.Add('TaxSummary', TaxObject);

        CrMemoObject.Add('InvoiceHeader', CrMemoHeaderObj);
        CrMemoObject.Add('InvoiceParty', PartyObject);
        CrMemoObject.Add('InvoiceDetail', CrMemoDetailObject);
        CrMemoObject.Add('InvoiceSummary', SummaryObject);
        MainObject.Add('Invoice', CrMemoObject);
        MainObject.WriteTo(JSONText);
        exit(JSONText);
    end;

    local procedure CheckJSONVATPostingSetup(DocumentType: Text; DocumentNo: Code[20]; LineNo: Integer; VATPercent: Decimal; VATPostingSetup: Record "VAT Posting Setup")
    begin
        if VATPercent < 0 then
            Error('%1 %2, line %3: VAT percentage %4 is invalid; it must be zero or greater.', DocumentType, DocumentNo, LineNo, VATPercent);
        if VATPercent > 0 then
            if VATPostingSetup."Tax Category" = '' then
                Error('%1 %2, line %3: Tax Category is missing in VAT Posting Setup. This value is required.', DocumentType, DocumentNo, LineNo);
    end;

    local procedure BuildTaxSummary(var VATAmountLine: Record "VAT Amount Line" temporary; CurrencyCode: Code[10]; LCYCode: Code[10]; DocumentType: Text; DocumentNo: Code[20]; IsForeignBuyer: Boolean): JsonObject
    var
        VATClause: Record "VAT Clause";
        VATClauseCode: Code[20];
        TaxCategoryCode: Code[10];
        TaxPercent: Decimal;
        TaxArray: JsonArray;
        TaxLineObject: JsonObject;
        TaxObject: JsonObject;
        AddedTaxRows: Dictionary of [Text, Boolean];
    begin
        if CurrencyCode = '' then
            CurrencyCode := LCYCode;
        if VATAmountLine.FindSet() then
            repeat
                Clear(TaxLineObject);
                TaxLineObject.Add('TaxableAmount', VATAmountLine."VAT Base");
                TaxLineObject.Add('TaxAmount', VATAmountLine."VAT Amount");
                GetTaxSummaryMapping(DocumentType, DocumentNo, VATAmountLine."VAT Identifier", VATAmountLine."VAT %", IsForeignBuyer, TaxCategoryCode, VATClauseCode, TaxPercent);
                TaxLineObject.Add('TaxCategoryCoded', TaxCategoryCode);
                TaxLineObject.Add('TaxPercent', TaxPercent);
                TaxLineObject.Add('TaxCurrencyCoded', CurrencyCode);
                if VATAmountLine."VAT %" = 0 then begin
                    if not VATClause.Get(VATClauseCode) then
                        Error('%1 %2: VAT Clause Code "%3" does not exist.', DocumentType, DocumentNo, VATClauseCode);
                    if DelChr(VATClause.Description, '<>', ' ') = '' then
                        Error('%1 %2: VAT Clause Description is blank for VAT Clause Code "%3".', DocumentType, DocumentNo, VATClause.Code);
                    TaxLineObject.Add('TaxExemptionReasonCode', VATClause.Code);
                    TaxLineObject.Add('TaxExemptionReason', VATClause.Description);
                end;
                TaxArray.Add(TaxLineObject);
                if not AddedTaxRows.ContainsKey(GetTaxRowKey(TaxCategoryCode, TaxPercent)) then
                    AddedTaxRows.Add(GetTaxRowKey(TaxCategoryCode, TaxPercent), true);
            until VATAmountLine.Next() = 0;
        // BC's VAT totals skip lines with zero amount (free items), so a category used on the lines
        // can be missing above. Every category and rate on the lines must have a row (PINT AE
        // aligned-ibrp-s-01), so the missing ones are added with 0 amounts.
        AddZeroAmountTaxRows(TaxArray, AddedTaxRows, CurrencyCode, DocumentType, DocumentNo, IsForeignBuyer);
        TaxObject.Add('Tax', TaxArray);
        exit(TaxObject);
    end;

    local procedure AddZeroAmountTaxRows(var TaxArray: JsonArray; var AddedTaxRows: Dictionary of [Text, Boolean]; CurrencyCode: Code[10]; DocumentType: Text; DocumentNo: Code[20]; IsForeignBuyer: Boolean)
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        SalesCrMemoLine: Record "Sales Cr.Memo Line";
    begin
        if DocumentType = 'Sales Invoice' then begin
            SalesInvoiceLine.SetRange("Document No.", DocumentNo);
            SalesInvoiceLine.SetFilter(Type, '<>%1', SalesInvoiceLine.Type::" ");
            SalesInvoiceLine.SetFilter(Quantity, '<>0');
            if SalesInvoiceLine.FindSet() then
                repeat
                    AddZeroAmountTaxRow(TaxArray, AddedTaxRows, SalesInvoiceLine."VAT Bus. Posting Group", SalesInvoiceLine."VAT Prod. Posting Group", SalesInvoiceLine."VAT %", CurrencyCode, DocumentType, DocumentNo, IsForeignBuyer);
                until SalesInvoiceLine.Next() = 0;
        end else begin
            SalesCrMemoLine.SetRange("Document No.", DocumentNo);
            SalesCrMemoLine.SetFilter(Type, '<>%1', SalesCrMemoLine.Type::" ");
            SalesCrMemoLine.SetFilter(Quantity, '<>0');
            if SalesCrMemoLine.FindSet() then
                repeat
                    AddZeroAmountTaxRow(TaxArray, AddedTaxRows, SalesCrMemoLine."VAT Bus. Posting Group", SalesCrMemoLine."VAT Prod. Posting Group", SalesCrMemoLine."VAT %", CurrencyCode, DocumentType, DocumentNo, IsForeignBuyer);
                until SalesCrMemoLine.Next() = 0;
        end;
    end;

    // same category rule as the lines: VAT % > 0 = Tax Category from VAT Posting Setup, VAT 0 = Z
    local procedure AddZeroAmountTaxRow(var TaxArray: JsonArray; var AddedTaxRows: Dictionary of [Text, Boolean]; VATBusPostingGroup: Code[20]; VATProdPostingGroup: Code[20]; VATPercent: Decimal; CurrencyCode: Code[10]; DocumentType: Text; DocumentNo: Code[20]; IsForeignBuyer: Boolean)
    var
        VATPostingSetup: Record "VAT Posting Setup";
        VATClause: Record "VAT Clause";
        Validator: Codeunit "I2I E-Invoice Validator";
        TaxLineObject: JsonObject;
        TaxCategoryCode: Code[10];
        VATClauseCode: Code[20];
    begin
        if VATPercent > 0 then begin
            if not VATPostingSetup.Get(VATBusPostingGroup, VATProdPostingGroup) then
                exit;
            TaxCategoryCode := VATPostingSetup."Tax Category";
        end else
            TaxCategoryCode := 'Z';
        if (TaxCategoryCode = '') or AddedTaxRows.ContainsKey(GetTaxRowKey(TaxCategoryCode, VATPercent)) then
            exit;

        TaxLineObject.Add('TaxableAmount', 0);
        TaxLineObject.Add('TaxAmount', 0);
        TaxLineObject.Add('TaxCategoryCoded', TaxCategoryCode);
        TaxLineObject.Add('TaxPercent', VATPercent);
        TaxLineObject.Add('TaxCurrencyCoded', CurrencyCode);
        if VATPercent = 0 then begin
            if not Validator.TryGetConfiguredZeroVATClauseCode(IsForeignBuyer, VATClauseCode) then
                Error('%1 %2: VAT Clause for %3 (VAT 0) is missing or invalid in E-Invoice Setup.', DocumentType, DocumentNo, GetVATClauseCountryName(IsForeignBuyer));
            if not VATClause.Get(VATClauseCode) then
                Error('%1 %2: VAT Clause Code "%3" does not exist.', DocumentType, DocumentNo, VATClauseCode);
            if DelChr(VATClause.Description, '<>', ' ') = '' then
                Error('%1 %2: VAT Clause Description is blank for VAT Clause Code "%3".', DocumentType, DocumentNo, VATClause.Code);
            TaxLineObject.Add('TaxExemptionReasonCode', VATClause.Code);
            TaxLineObject.Add('TaxExemptionReason', VATClause.Description);
        end;
        TaxArray.Add(TaxLineObject);
        AddedTaxRows.Add(GetTaxRowKey(TaxCategoryCode, VATPercent), true);
    end;

    local procedure GetTaxRowKey(TaxCategoryCode: Code[10]; TaxPercent: Decimal): Text
    begin
        exit(TaxCategoryCode + '|' + Format(TaxPercent, 0, 9));
    end;

    local procedure GetTaxSummaryMapping(DocumentType: Text; DocumentNo: Code[20]; VATIdentifier: Code[20]; VATPercent: Decimal; IsForeignBuyer: Boolean; var TaxCategoryCode: Code[10]; var VATClauseCode: Code[20]; var TaxPercent: Decimal)
    var
        SalesCrMemoLine: Record "Sales Cr.Memo Line";
        SalesInvoiceLine: Record "Sales Invoice Line";
        VATPostingSetup: Record "VAT Posting Setup";
        Validator: Codeunit "I2I E-Invoice Validator";
        SelectedTaxCategoryCode: Code[10];
        SelectedLineNo: Integer;
        FoundMatchingLine: Boolean;
    begin
        TaxPercent := VATPercent;
        if VATPercent = 0 then begin
            TaxCategoryCode := 'Z';
            if not Validator.TryGetConfiguredZeroVATClauseCode(IsForeignBuyer, VATClauseCode) then
                Error('%1 %2: VAT Clause for %3 (VAT 0) is missing or invalid in E-Invoice Setup.', DocumentType, DocumentNo, GetVATClauseCountryName(IsForeignBuyer));
        end;

        if DocumentType = 'Sales Invoice' then begin
            SalesInvoiceLine.SetRange("Document No.", DocumentNo);
            SalesInvoiceLine.SetRange("VAT Identifier", VATIdentifier);
            SalesInvoiceLine.SetRange("VAT %", VATPercent);
            SalesInvoiceLine.SetFilter(Type, '<>%1', SalesInvoiceLine.Type::" ");
            SalesInvoiceLine.SetFilter(Quantity, '<>0');
            if SalesInvoiceLine.FindSet() then
                repeat
                    if not VATPostingSetup.Get(SalesInvoiceLine."VAT Bus. Posting Group", SalesInvoiceLine."VAT Prod. Posting Group") then
                        Error('%1 %2, line %3: VAT Posting Setup is missing for VAT Bus. Posting Group "%4" and VAT Prod. Posting Group "%5".', DocumentType, DocumentNo, SalesInvoiceLine."Line No.", SalesInvoiceLine."VAT Bus. Posting Group", SalesInvoiceLine."VAT Prod. Posting Group");
                    if VATPercent > 0 then begin
                        if VATPostingSetup."Tax Category" = '' then
                            Error('%1 %2, line %3: Tax Category is missing in VAT Posting Setup. This value is required.', DocumentType, DocumentNo, SalesInvoiceLine."Line No.");
                        if not FoundMatchingLine then begin
                            SelectedTaxCategoryCode := VATPostingSetup."Tax Category";
                            SelectedLineNo := SalesInvoiceLine."Line No.";
                            FoundMatchingLine := true;
                        end else
                            if SelectedTaxCategoryCode <> VATPostingSetup."Tax Category" then
                                Error('%1 %2, line %3: Tax Category "%4" conflicts with line %5 for VAT Identifier "%6" and VAT rate %7.', DocumentType, DocumentNo, SalesInvoiceLine."Line No.", VATPostingSetup."Tax Category", SelectedLineNo, VATIdentifier, VATPercent);
                    end else
                        FoundMatchingLine := true;
                until SalesInvoiceLine.Next() = 0;
        end else begin
            SalesCrMemoLine.SetRange("Document No.", DocumentNo);
            SalesCrMemoLine.SetRange("VAT Identifier", VATIdentifier);
            SalesCrMemoLine.SetRange("VAT %", VATPercent);
            SalesCrMemoLine.SetFilter(Type, '<>%1', SalesCrMemoLine.Type::" ");
            SalesCrMemoLine.SetFilter(Quantity, '<>0');
            if SalesCrMemoLine.FindSet() then
                repeat
                    if not VATPostingSetup.Get(SalesCrMemoLine."VAT Bus. Posting Group", SalesCrMemoLine."VAT Prod. Posting Group") then
                        Error('%1 %2, line %3: VAT Posting Setup is missing for VAT Bus. Posting Group "%4" and VAT Prod. Posting Group "%5".', DocumentType, DocumentNo, SalesCrMemoLine."Line No.", SalesCrMemoLine."VAT Bus. Posting Group", SalesCrMemoLine."VAT Prod. Posting Group");
                    if VATPercent > 0 then begin
                        if VATPostingSetup."Tax Category" = '' then
                            Error('%1 %2, line %3: Tax Category is missing in VAT Posting Setup. This value is required.', DocumentType, DocumentNo, SalesCrMemoLine."Line No.");
                        if not FoundMatchingLine then begin
                            SelectedTaxCategoryCode := VATPostingSetup."Tax Category";
                            SelectedLineNo := SalesCrMemoLine."Line No.";
                            FoundMatchingLine := true;
                        end else
                            if SelectedTaxCategoryCode <> VATPostingSetup."Tax Category" then
                                Error('%1 %2, line %3: Tax Category "%4" conflicts with line %5 for VAT Identifier "%6" and VAT rate %7.', DocumentType, DocumentNo, SalesCrMemoLine."Line No.", VATPostingSetup."Tax Category", SelectedLineNo, VATIdentifier, VATPercent);
                    end else
                        FoundMatchingLine := true;
                until SalesCrMemoLine.Next() = 0;
        end;

        if not FoundMatchingLine then
            Error('%1 %2: no source line matches VAT Identifier "%3" at rate %4.', DocumentType, DocumentNo, VATIdentifier, VATPercent);
        if VATPercent > 0 then
            TaxCategoryCode := SelectedTaxCategoryCode;
    end;

    local procedure GetVATClauseCountryName(IsForeignBuyer: Boolean): Text[10]
    begin
        if IsForeignBuyer then
            exit('Export');
        exit('AE');
    end;

    local procedure GetCleanTRN(DocumentNo: Code[20]; PartyName: Text; RawTRN: Text): Text
    var
        TRN: Text;
        Position: Integer;
        Character: Text[1];
    begin
        TRN := DelChr(RawTRN, '=', ' -');
        if (StrLen(TRN) <> 15) or (CopyStr(TRN, 1, 1) <> '1') or (CopyStr(TRN, 14, 2) <> '03') then
            Error('Document %1: %2 VAT Registration No. "%3" is invalid; expected a 15-digit UAE TRN starting with 1 and ending with 03.', DocumentNo, PartyName, RawTRN);
        for Position := 1 to StrLen(TRN) do begin
            Character := CopyStr(TRN, Position, 1);
            if StrPos('0123456789', Character) = 0 then
                Error('Document %1: %2 VAT Registration No. "%3" contains non-numeric character "%4" at position %5.', DocumentNo, PartyName, RawTRN, Character, Position);
        end;
        exit(TRN);
    end;

    local procedure GetCountryISOCode(DocumentNo: Code[20]; PartyName: Text; CountryCode: Code[10]): Code[10]
    var
        Country: Record "Country/Region";
    begin
        if (CountryCode <> '') and Country.Get(CountryCode) and (Country."ISO Code" <> '') then
            exit(Country."ISO Code");
        Error('Document %1: %2 Country/Region Code "%3" is blank, unknown, or has no ISO Code.', DocumentNo, PartyName, CountryCode);
    end;

    local procedure CheckEmirate(DocumentNo: Code[20]; PartyName: Text; CountryISO: Code[10]; State: Text)
    var
        NormalizedState: Text;
    begin
        if CountryISO <> 'AE' then
            exit;
        NormalizedState := NormalizeEmirateCode(State);
        if not (NormalizedState in ['AUH', 'DXB', 'SHJ', 'AJM', 'UAQ', 'RAK', 'FUJ']) then
            Error('Document %1: %2 County "%3" is not a valid UAE emirate code; expected AUH, DXB, SHJ, AJM, UAQ, RAK, or FUJ.', DocumentNo, PartyName, State);
    end;

    local procedure NormalizeEmirateCode(State: Text): Text
    begin
        exit(UpperCase(DelChr(State, '<>', ' ')));
    end;

    local procedure FormatInvoiceIssueDate(PostingDate: Date; CreatedAt: DateTime): Text[100]
    var
        UTCOffset: Duration;
        UAETime: Text[8];
    begin
        UTCOffset := 4 * 60 * 60 * 1000;
        UAETime := CopyStr(Format(CreatedAt + UTCOffset, 0, 9), 12, 8);
        exit(Format(PostingDate, 0, '<Year4>-<Month,2>-<Day,2>') + 'T' + UAETime);
    end;

    local procedure AddTextIfNotBlank(var Target: JsonObject; PropertyName: Text; Value: Text)
    begin
        Value := DelChr(Value, '<>', ' ');
        if Value <> '' then
            Target.Add(PropertyName, Value);
    end;

    var
        JSONValidationFailedErr: Label 'E-invoice JSON cannot be generated because validation failed:\%1', Comment = '%1 = document validation errors';
}