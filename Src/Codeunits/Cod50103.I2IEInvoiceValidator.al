codeunit 50103 "I2I E-Invoice Validator"
{
    var
        // errors per line, filled while ValidateLine runs (used by the e-invoice preview)
        LineErrors: Dictionary of [Integer, Text];
        CurrentLineNo: Integer;
        BuyerLbl: Label 'Buyer';
        InvalidAppliesToTypeErr: Label 'Credit memo applies-to document type must be Invoice.';
        InvalidCountryErr: Label 'Invalid country/region for %1.';
        InvalidCurrencyErr: Label 'Document currency is missing or has no ISO code.';
        InvalidCurrencyFactorErr: Label 'Currency factor must not be zero for a foreign-currency document.';
        InvalidEmirateErr: Label 'Invalid emirate %2 for %1.';
        InvalidHSCodeErr: Label 'Item %1: Tariff No. must contain digits only.', Comment = '%1 = item number';
        UnsupportedVATPercentErr: Label 'Document %1, line %2: VAT percentage %3 is unsupported. Only 0 and 5 are supported.', Comment = '%1 = document no., %2 = line no., %3 = line VAT percentage';
        InvalidPostedVATPercentErr: Label 'Document %1, line %2: VAT percentage %3 is invalid; it must be zero or greater.', Comment = '%1 = document no., %2 = line no., %3 = line VAT percentage';
        InvalidTaxCategoryForVATRateErr: Label 'Document %1, line %2: VAT Posting Setup Tax Category is "%3"; expected "%4" for line VAT %5.', Comment = '%1 = document no., %2 = line no., %3 = actual Tax Category, %4 = expected Tax Category, %5 = line VAT percentage';
        InvalidExportTaxCategoryErr: Label 'Document %1, line %2: VAT Posting Setup Tax Category "%3" is unsupported for UC10 Exports; expected S or Z.', Comment = '%1 = document no., %2 = line no., %3 = actual Tax Category';
        ExportLineVATAmountErr: Label 'Document %1, line %2: UC10 Exports requires zero VAT amount on each line; actual line VAT amount is %3.', Comment = '%1 = document no., %2 = line no., %3 = line VAT amount';
        MissingTaxCategoryErr: Label 'Document %1, line %2: Tax Category is missing in VAT Posting Setup. This value is required.', Comment = '%1 = document no., %2 = line no.';
        MissingConfiguredVATClauseErr: Label 'Document %1, line %2: VAT Clause for %3 (VAT 0) is missing or invalid in E-Invoice Setup.', Comment = '%1 = document no., %2 = line no., %3 = AE or Export';
        InvalidConfiguredVATClauseErr: Label 'Document %1, line %2: VAT Clause Code "%3" from E-Invoice Setup does not exist in VAT Clause.', Comment = '%1 = document no., %2 = line no., %3 = clause code';
        MissingVATClauseDescriptionErr: Label 'Document %1, line %2: VAT Clause Code "%3" has a blank description.', Comment = '%1 = document no., %2 = line no., %3 = clause code';
        MissingExportVATClauseErr: Label 'Document %1, Line %2: VAT Clause Code is missing in VAT Posting Setup. This value is required.', Comment = '%1 = document no., %2 = line no.';
        InvalidTRNErr: Label 'Invalid TRN for %1: it must be 15 digits, start with 1 and end with 03.', Comment = '%1 = Seller or Buyer';
        MissingPaymentMethodErr: Label 'Payment Method Code is missing on the document and on the customer. A tax invoice must state how the buyer pays.';
        MissingPaymentMeansErr: Label 'Payment Method %1: Payment Means Code is missing (for example 30 = credit transfer).', Comment = '%1 = payment method code';
        MissingPaymentAccountIdentifierErr: Label 'Document %1: Payment Means Code 30 (credit transfer) requires an IBAN. Populate the selected Company Bank Account IBAN or Company Information IBAN.', Comment = '%1 = document number';
        MissingBuyerAddressLineErr: Label 'Document %1: Bill-to Address is required for Buyer address line 1.', Comment = '%1 = document number';
        MissingBuyerSubdivisionErr: Label 'Document %1: Bill-to City is required; for a non-UAE buyer it is sent as the country subdivision.', Comment = '%1 = document number';
        MissingDeliveryCountryErr: Label 'Document %1: Ship-to Country/Region Code is required for an export invoice.', Comment = '%1 = document number';
        InvalidDeliveryCountryErr: Label 'Document %1: Ship-to Country/Region Code "%2" is invalid or has no ISO Code.', Comment = '%1 = document number, %2 = country/region code';
        MissingDeliveryFieldErr: Label 'Document %1: Ship-to %2 is required when the export delivery country is outside AE.', Comment = '%1 = document number, %2 = required Ship-to field';
        InvalidVATSetupErr: Label 'Document %1, line %2: no VAT Posting Setup exists for VAT Bus. Posting Group %3 and VAT Prod. Posting Group %4.', Comment = '%1 = document no., %2 = line no., %3 = actual VAT business posting group, %4 = actual VAT product posting group';
        InvalidVATClauseCodeErr: Label 'Line %1 has a VAT Clause Code that must start with VATEX-AE-.', Comment = '%1 = line number';
        InvoiceDiscountErr: Label 'Line %1 has an invoice discount, which is not supported.';
        MissingBankAccountErr: Label 'Bank account %1 does not exist.', Comment = '%1 = bank account code';
        MissingAppliesToErr: Label 'Credit memo has no original invoice: fill Applies-to Doc. No., or Invoice Reference with Update Document (it could not be found in the Sales Order Staging).';
        MissingBillToCustomerErr: Label 'Bill-to customer %1 does not exist.', Comment = '%1 = customer number';
        MissingCompanyInformationErr: Label 'Company Information is not configured.';
        MissingDocumentErr: Label 'Posted %1 %2 could not be found.';
        MissingFieldErr: Label '%1 is required for %2.';
        MissingGLSetupErr: Label 'General Ledger Setup is not configured.';
        MissingItemErr: Label 'Item %1 does not exist.', Comment = '%1 = item number';
        MissingHSCodeErr: Label 'Item %1: Tariff No. (HS code) is missing.', Comment = '%1 = item number';
        MissingLCYErr: Label 'LCY Code must be filled when document currency is blank.';
        MissingOriginalInvoiceErr: Label 'The original posted sales invoice could not be found.';
        MissingUoMErr: Label 'Line %1: no unit of measure.', Comment = '%1 = line number';
        MissingVATClauseErr: Label 'Line %1 requires a VAT clause and clause description.';
        NoLinesErr: Label 'The document contains no lines.';
        NonAESellerErr: Label 'Seller must be in the UAE.';
        SellerLbl: Label 'Seller';
        TotalsMismatchErr: Label 'Document totals do not match line net and gross totals.';
        UnsupportedLineErr: Label 'Line %1 has an unsupported line type. Only Item and G/L Account lines can be sent (not Resource, Fixed Asset or Charge (Item)).', Comment = '%1 = line number';
        WrongDocumentTypeErr: Label 'The current document is not a %1.';
        UoMNoIntlCodeErr: Label 'Unit of measure %1: International Standard Code is missing (e.g. H87).', Comment = '%1 = unit of measure code';
        ProblemCountLbl: Label '%1 problem(s) to fix:', Comment = '%1 = number of problems';

    procedure ValidateInvoice(DocumentNo: Code[20]; var Errors: List of [Text]): Boolean
    var
        CompanyInformation: Record "Company Information";
        Customer: Record Customer;
        Item: Record Item;
        Header: Record "Sales Invoice Header";
        Line: Record "Sales Invoice Line";
        BuyerName: Text;
        BuyerAddress: Text;
        BuyerAddress2: Text;
        BuyerCity: Text;
        BuyerState: Text;
        BuyerCountryCode: Code[10];
        BuyerTRN: Text;
        IsForeignBuyer: Boolean;
        IsExport: Boolean;
        IsExportCandidate: Boolean;
        DeliveryStreet: Text;
        DeliveryCity: Text;
        DeliveryCounty: Text;
        DeliveryCountryRegionCode: Code[10];
        DeliveryPostCode: Text;
        LineGross: Decimal;
        LineNet: Decimal;
        ExportableCount: Integer;
        LineCount: Integer;
        CheckItemNo: Code[20];
        CheckUoMCode: Code[10];
        IsGoods: Boolean;
        AllowBlankUoM: Boolean;
    begin
        Clear(LineErrors);
        if not Header.Get(DocumentNo) then begin
            AddError(Errors, StrSubstNo(MissingDocumentErr, 'sales invoice', DocumentNo));
            exit(false);
        end;
        Header.CalcFields(Amount, "Amount Including VAT");
        if CompanyInformation.Get() then
            CheckParty(Errors, SellerLbl, CompanyInformation."VAT Registration No.", CompanyInformation.Name, CompanyInformation.Address, CompanyInformation."Address 2", CompanyInformation.City, CompanyInformation.County, CompanyInformation."Country/Region Code", true, false)
        else
            AddError(Errors, MissingCompanyInformationErr);
        if not Customer.Get(Header."Bill-to Customer No.") then begin
            Clear(Customer);
            AddError(Errors, StrSubstNo(MissingBillToCustomerErr, Header."Bill-to Customer No."));
        end;
        BuyerTRN := GetBuyerTRN(Header."VAT Registration No.", Header."Bill-to Customer No.");
        BuyerName := GetBuyerValue(Header."Bill-to Name", Customer.Name);
        BuyerAddress := GetBuyerValue(Header."Bill-to Address", Customer.Address);
        BuyerAddress2 := GetBuyerValue(Header."Bill-to Address 2", Customer."Address 2");
        BuyerCity := GetBuyerValue(Header."Bill-to City", Customer.City);
        BuyerCountryCode := GetBuyerCountryCode(Header."Bill-to Country/Region Code", Customer."Country/Region Code");
        BuyerState := GetBuyerCounty(Header."Bill-to County", Customer.County, BuyerCountryCode);
        ClassifySalesDocument(BuyerCountryCode, Header."Amount Including VAT" - Header.Amount, IsForeignBuyer, IsExport);
        IsExportCandidate := IsExport or (IsForeignBuyer and (Header."Amount Including VAT" = Header.Amount));
        CheckParty(Errors, BuyerLbl, BuyerTRN, BuyerName, BuyerAddress, BuyerAddress2, BuyerCity, BuyerState, BuyerCountryCode, false, IsForeignBuyer);
        if DelChr(BuyerAddress, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingBuyerAddressLineErr, DocumentNo));
        // non-UAE buyer: the City is sent as the country subdivision
        if IsForeignBuyer and (DelChr(BuyerCity, '<>', ' ') = '') then
            AddError(Errors, StrSubstNo(MissingBuyerSubdivisionErr, DocumentNo));
        if IsExport then begin
            GetInvoiceDeliveryInformation(Header, DeliveryStreet, DeliveryCity, DeliveryCounty, DeliveryCountryRegionCode, DeliveryPostCode);
            CheckDeliveryInformation(Errors, DocumentNo, DeliveryStreet, DeliveryCity, DeliveryCounty, DeliveryCountryRegionCode, true);
        end;
        CheckCurrency(Errors, Header."Currency Code", Header."Currency Factor");
        CheckBankAccount(Errors, Header."Company Bank Account Code");
        CheckPaymentMeans(Errors, Header."Payment Method Code", Header."Bill-to Customer No.");
        CheckInvoicePaymentAccountIdentifier(Errors, DocumentNo, GetPaymentMethodCode(Header."Payment Method Code", Header."Bill-to Customer No."), Header."Company Bank Account Code", CompanyInformation.IBAN);
        Line.SetRange("Document No.", DocumentNo);
        Line.SetFilter(Type, '<>%1', Line.Type::" ");
        Line.SetFilter(Quantity, '<>0');
        if Line.FindSet() then begin
            repeat
                LineCount += 1;
                GetLineCheckValues(Line.Type, Line."No.", Line."Description 2", Line."Unit of Measure Code", CheckItemNo, CheckUoMCode, IsGoods, AllowBlankUoM);
                ValidateLine(Errors, DocumentNo, Line."Line No.", Line.Description, CheckUoMCode, AllowBlankUoM, Line."VAT Bus. Posting Group", Line."VAT Prod. Posting Group", Line."VAT %", Line.Amount, Line."Amount Including VAT", Line."Inv. Discount Amount", CheckItemNo, IsGoods, true, true, IsExportCandidate, true, IsForeignBuyer, IsExportableInvoiceLine(Line, Item), LineNet, LineGross, ExportableCount);
            until Line.Next() = 0
        end else
            AddError(Errors, NoLinesErr);
        if (LineCount > 0) and (ExportableCount = 0) then
            AddError(Errors, NoLinesErr);
        CheckTotals(Errors, Header.Amount, Header."Amount Including VAT", LineNet, LineGross);
        exit(Errors.Count() = 0);
    end;

    procedure ValidateCreditMemo(DocumentNo: Code[20]; var Errors: List of [Text]): Boolean
    var
        CompanyInformation: Record "Company Information";
        Customer: Record Customer;
        Item: Record Item;
        Header: Record "Sales Cr.Memo Header";
        Line: Record "Sales Cr.Memo Line";
        OriginalInvoice: Record "Sales Invoice Header";
        BuyerName: Text;
        BuyerAddress: Text;
        BuyerAddress2: Text;
        BuyerCity: Text;
        BuyerState: Text;
        BuyerCountryCode: Code[10];
        BuyerTRN: Text;
        IsForeignBuyer: Boolean;
        InvoiceReference: Codeunit "I2I E-Inv. Invoice Reference";
        PrecedingInvoiceNo: Code[20];
        IsExport: Boolean;
        DeliveryStreet: Text;
        DeliveryCity: Text;
        DeliveryCounty: Text;
        DeliveryCountryRegionCode: Code[10];
        DeliveryPostCode: Text;
        LineGross: Decimal;
        LineNet: Decimal;
        ExportableCount: Integer;
        LineCount: Integer;
        CheckItemNo: Code[20];
        CheckUoMCode: Code[10];
        IsGoods: Boolean;
        AllowBlankUoM: Boolean;
    begin
        Clear(LineErrors);
        if not Header.Get(DocumentNo) then begin
            AddError(Errors, StrSubstNo(MissingDocumentErr, 'sales credit memo', DocumentNo));
            exit(false);
        end;
        Header.CalcFields(Amount, "Amount Including VAT");
        if CompanyInformation.Get() then
            CheckParty(Errors, SellerLbl, CompanyInformation."VAT Registration No.", CompanyInformation.Name, CompanyInformation.Address, CompanyInformation."Address 2", CompanyInformation.City, CompanyInformation.County, CompanyInformation."Country/Region Code", true, false)
        else
            AddError(Errors, MissingCompanyInformationErr);
        if not Customer.Get(Header."Bill-to Customer No.") then begin
            Clear(Customer);
            AddError(Errors, StrSubstNo(MissingBillToCustomerErr, Header."Bill-to Customer No."));
        end;
        BuyerTRN := GetBuyerTRN(Header."VAT Registration No.", Header."Bill-to Customer No.");
        BuyerName := GetBuyerValue(Header."Bill-to Name", Customer.Name);
        BuyerAddress := GetBuyerValue(Header."Bill-to Address", Customer.Address);
        BuyerAddress2 := GetBuyerValue(Header."Bill-to Address 2", Customer."Address 2");
        BuyerCity := GetBuyerValue(Header."Bill-to City", Customer.City);
        BuyerCountryCode := GetBuyerCountryCode(Header."Bill-to Country/Region Code", Customer."Country/Region Code");
        BuyerState := GetBuyerCounty(Header."Bill-to County", Customer.County, BuyerCountryCode);
        // same export rule as invoices: foreign buyer and no VAT = export
        ClassifySalesDocument(BuyerCountryCode, Header."Amount Including VAT" - Header.Amount, IsForeignBuyer, IsExport);
        CheckParty(Errors, BuyerLbl, BuyerTRN, BuyerName, BuyerAddress, BuyerAddress2, BuyerCity, BuyerState, BuyerCountryCode, false, IsForeignBuyer);
        if IsExport then begin
            GetCrMemoDeliveryInformation(Header, DeliveryStreet, DeliveryCity, DeliveryCounty, DeliveryCountryRegionCode, DeliveryPostCode);
            CheckDeliveryInformation(Errors, DocumentNo, DeliveryStreet, DeliveryCity, DeliveryCounty, DeliveryCountryRegionCode, true);
        end;
        CheckCurrency(Errors, Header."Currency Code", Header."Currency Factor");
        CheckBankAccount(Errors, Header."Company Bank Account Code");
        // // original invoice: Applies-to Doc. No., else Invoice Reference, else Sales Order Staging
        // PrecedingInvoiceNo := InvoiceReference.GetPrecedingInvoiceNo(Header);
        // if PrecedingInvoiceNo = '' then
        //     AddError(Errors, MissingAppliesToErr)
        // else begin
        //     if (Header."Applies-to Doc. No." <> '') and (Header."Applies-to Doc. Type" <> Header."Applies-to Doc. Type"::Invoice) then
        //         AddError(Errors, InvalidAppliesToTypeErr);
        //     if not OriginalInvoice.Get(PrecedingInvoiceNo) then
        //         AddError(Errors, MissingOriginalInvoiceErr);
        // end;

        Line.SetRange("Document No.", DocumentNo);
        Line.SetFilter(Type, '<>%1', Line.Type::" ");
        Line.SetFilter(Quantity, '<>0');
        if Line.FindSet() then begin
            repeat
                LineCount += 1;
                GetLineCheckValues(Line.Type, Line."No.", Line."Description 2", Line."Unit of Measure Code", CheckItemNo, CheckUoMCode, IsGoods, AllowBlankUoM);
                ValidateLine(Errors, DocumentNo, Line."Line No.", Line.Description, CheckUoMCode, AllowBlankUoM, Line."VAT Bus. Posting Group", Line."VAT Prod. Posting Group", Line."VAT %", Line.Amount, Line."Amount Including VAT", Line."Inv. Discount Amount", CheckItemNo, IsGoods, true, false, false, true, IsForeignBuyer, IsExportableCreditMemoLine(Line, Item), LineNet, LineGross, ExportableCount);
            until Line.Next() = 0
        end else
            AddError(Errors, NoLinesErr);
        if (LineCount > 0) and (ExportableCount = 0) then
            AddError(Errors, NoLinesErr);
        CheckTotals(Errors, Header.Amount, Header."Amount Including VAT", LineNet, LineGross);
        exit(Errors.Count() = 0);
    end;

    procedure ValidateSalesOrder(SalesHeader: Record "Sales Header"; var Errors: List of [Text]): Boolean
    begin
        if SalesHeader."Document Type" <> SalesHeader."Document Type"::Order then
            AddError(Errors, StrSubstNo(WrongDocumentTypeErr, 'sales order'));
        ValidateUnpostedSalesDocument(SalesHeader, Errors);
        exit(Errors.Count() = 0);
    end;

    procedure ValidateSalesInvoice(SalesHeader: Record "Sales Header"; var Errors: List of [Text]): Boolean
    begin
        if SalesHeader."Document Type" <> SalesHeader."Document Type"::Invoice then
            AddError(Errors, StrSubstNo(WrongDocumentTypeErr, 'sales invoice'));
        ValidateUnpostedSalesDocument(SalesHeader, Errors);
        exit(Errors.Count() = 0);
    end;

    procedure FormatValidationErrors(Errors: List of [Text]): Text
    var
        TypeHelper: Codeunit "Type Helper";
        ErrorText: Text;
        ErrorIndex: Integer;
    begin
        // a backslash only breaks lines in the message template itself, not in a %1 value, so use a real line feed
        ErrorText := StrSubstNo(ProblemCountLbl, Errors.Count());
        for ErrorIndex := 1 to Errors.Count() do
            ErrorText += TypeHelper.LFSeparator() + Format(ErrorIndex) + '. ' + Errors.Get(ErrorIndex);
        exit(ErrorText);
    end;

    // Customer data rule used everywhere: the document value is used when it is valid;
    // when it is empty or wrong, the bill-to customer's value is used if that one is valid.
    // If neither is valid, the document value is kept so the error message shows it.

    procedure GetPaymentMethodCode(DocumentPaymentMethodCode: Code[10]; BillToCustomerNo: Code[20]): Code[10]
    var
        Customer: Record Customer;
    begin
        // valid = the payment method exists and has a Payment Means Code
        if HasPaymentMeansCode(DocumentPaymentMethodCode) then
            exit(DocumentPaymentMethodCode);
        if BillToCustomerNo <> '' then
            if Customer.Get(BillToCustomerNo) then
                if HasPaymentMeansCode(Customer."Payment Method Code") or (DocumentPaymentMethodCode = '') then
                    exit(Customer."Payment Method Code");
        exit(DocumentPaymentMethodCode);
    end;

    local procedure HasPaymentMeansCode(PaymentMethodCode: Code[10]): Boolean
    var
        PaymentMethod: Record "Payment Method";
    begin
        if PaymentMethodCode = '' then
            exit(false);
        if not PaymentMethod.Get(PaymentMethodCode) then
            exit(false);
        exit(PaymentMethod."Payment Means Code" <> '');
    end;

    // valid = the country exists and has an ISO Code
    procedure GetBuyerCountryCode(DocumentCountryCode: Code[10]; CustomerCountryCode: Code[10]): Code[10]
    begin
        if IsValidCountryCode(DocumentCountryCode) then
            exit(DocumentCountryCode);
        if IsValidCountryCode(CustomerCountryCode) or (DocumentCountryCode = '') then
            exit(CustomerCountryCode);
        exit(DocumentCountryCode);
    end;

    local procedure IsValidCountryCode(CountryCode: Code[10]): Boolean
    var
        Country: Record "Country/Region";
    begin
        if CountryCode = '' then
            exit(false);
        if not Country.Get(CountryCode) then
            exit(false);
        exit(Country."ISO Code" <> '');
    end;

    // UAE: valid = an emirate code (AUH, DXB, ...). Other countries: valid = not empty.
    procedure GetBuyerCounty(DocumentCounty: Text; CustomerCounty: Text; CountryCode: Code[10]): Text
    begin
        if not IsUAECountry(CountryCode) then
            exit(GetBuyerValue(DocumentCounty, CustomerCounty));
        if IsEmirateCode(DocumentCounty) then
            exit(DocumentCounty);
        if IsEmirateCode(CustomerCounty) or (DelChr(DocumentCounty, '<>', ' ') = '') then
            exit(CustomerCounty);
        exit(DocumentCounty);
    end;

    local procedure IsUAECountry(CountryCode: Code[10]): Boolean
    var
        Country: Record "Country/Region";
    begin
        if not Country.Get(CountryCode) then
            exit(false);
        exit(Country."ISO Code" = 'AE');
    end;

    local procedure IsEmirateCode(County: Text): Boolean
    begin
        exit(UpperCase(DelChr(County, '<>', ' ')) in ['AUH', 'DXB', 'SHJ', 'AJM', 'UAQ', 'RAK', 'FUJ']);
    end;

    procedure GetInvoiceDeliveryInformation(SalesInvoiceHeader: Record "Sales Invoice Header"; var Street: Text; var City: Text; var County: Text; var CountryRegionCode: Code[10]; var PostCode: Text)
    var
        Customer: Record Customer;
        CustomerFound: Boolean;
    begin
        if SalesInvoiceHeader."Sell-to Customer No." <> '' then
            CustomerFound := Customer.Get(SalesInvoiceHeader."Sell-to Customer No.");
        if not CustomerFound then begin
            Clear(Customer);
            if SalesInvoiceHeader."Bill-to Customer No." <> '' then
                CustomerFound := Customer.Get(SalesInvoiceHeader."Bill-to Customer No.");
        end;

        Street := GetBuyerValue(SalesInvoiceHeader."Ship-to Address", Customer.Address);
        City := GetBuyerValue(SalesInvoiceHeader."Ship-to City", Customer.City);
        CountryRegionCode := GetBuyerCountryCode(SalesInvoiceHeader."Ship-to Country/Region Code", Customer."Country/Region Code");
        County := GetBuyerCounty(SalesInvoiceHeader."Ship-to County", Customer.County, CountryRegionCode);
        // delivery outside the UAE: the City is sent as the country subdivision
        if not IsUAECountry(CountryRegionCode) then
            County := City;
        PostCode := GetBuyerValue(SalesInvoiceHeader."Ship-to Post Code", Customer."Post Code");
    end;

    // valid = a UAE TRN (15 digits, starts with 1, ends with 03)
    // delivery address of an export credit memo: Ship-to fields, customer data when empty or wrong
    procedure GetCrMemoDeliveryInformation(SalesCrMemoHeader: Record "Sales Cr.Memo Header"; var Street: Text; var City: Text; var County: Text; var CountryRegionCode: Code[10]; var PostCode: Text)
    var
        Customer: Record Customer;
        CustomerFound: Boolean;
    begin
        if SalesCrMemoHeader."Sell-to Customer No." <> '' then
            CustomerFound := Customer.Get(SalesCrMemoHeader."Sell-to Customer No.");
        if not CustomerFound then begin
            Clear(Customer);
            if SalesCrMemoHeader."Bill-to Customer No." <> '' then
                CustomerFound := Customer.Get(SalesCrMemoHeader."Bill-to Customer No.");
        end;

        Street := GetBuyerValue(SalesCrMemoHeader."Ship-to Address", Customer.Address);
        City := GetBuyerValue(SalesCrMemoHeader."Ship-to City", Customer.City);
        CountryRegionCode := GetBuyerCountryCode(SalesCrMemoHeader."Ship-to Country/Region Code", Customer."Country/Region Code");
        County := GetBuyerCounty(SalesCrMemoHeader."Ship-to County", Customer.County, CountryRegionCode);
        // delivery outside the UAE: the City is sent as the country subdivision
        if not IsUAECountry(CountryRegionCode) then
            County := City;
        PostCode := GetBuyerValue(SalesCrMemoHeader."Ship-to Post Code", Customer."Post Code");
    end;

    procedure GetBuyerTRN(PostedTRN: Text; BillToCustomerNo: Code[20]): Text
    var
        Customer: Record Customer;
    begin
        if IsValidUAETrn(PostedTRN) then
            exit(PostedTRN);
        if BillToCustomerNo <> '' then
            if Customer.Get(BillToCustomerNo) then
                if IsValidUAETrn(Customer."VAT Registration No.") or (DelChr(PostedTRN, '=', ' -') = '') then
                    exit(Customer."VAT Registration No.");
        exit(PostedTRN);
    end;

    procedure ClassifySalesDocument(BillToCountryRegionCode: Code[10]; VATAmount: Decimal; var IsForeignBuyer: Boolean; var IsExport: Boolean)
    begin
        IsForeignBuyer := IsCountryOutsideAE(BillToCountryRegionCode);
        IsExport := IsForeignBuyer and (VATAmount = 0);
    end;

    procedure TryGetExpectedTaxCategoryCode(VATPercent: Decimal; var TaxCategoryCode: Code[10]): Boolean
    begin
        Clear(TaxCategoryCode);
        if VATPercent = 0 then begin
            TaxCategoryCode := 'Z';
            exit(true);
        end;
        if VATPercent = 5 then begin
            TaxCategoryCode := 'S';
            exit(true);
        end;
        exit(false);
    end;

    procedure TryGetConfiguredZeroVATClauseCode(IsForeignBuyer: Boolean; var VATClauseCode: Code[20]): Boolean
    var
        EInvoiceSetup: Record "I2I E-Invoice Setup";
        ConfiguredClauseCode: Text[250];
    begin
        Clear(VATClauseCode);
        if not EInvoiceSetup.Get() then
            exit(false);
        if IsForeignBuyer then
            ConfiguredClauseCode := EInvoiceSetup."I2I VAT Clause Export(VAT 0)"
        else
            ConfiguredClauseCode := EInvoiceSetup."I2I VAT Clause for AE(VAT 0)";
        if (ConfiguredClauseCode = '') or (StrLen(ConfiguredClauseCode) > MaxStrLen(VATClauseCode)) then
            exit(false);
        VATClauseCode := ConfiguredClauseCode;
        exit(VATClauseCode <> '');
    end;

    procedure IsCountryOutsideAE(CountryRegionCode: Code[10]): Boolean
    var
        Country: Record "Country/Region";
    begin
        if not Country.Get(CountryRegionCode) then
            exit(false);
        exit((Country."ISO Code" <> '') and (Country."ISO Code" <> 'AE'));
    end;

    procedure IsValidUAETrn(RawTRN: Text): Boolean
    var
        TRN: Text;
    begin
        TRN := DelChr(RawTRN, '=', ' -');
        exit((StrLen(TRN) = 15) and (DelChr(TRN, '=', '0123456789') = '') and
             (CopyStr(TRN, 1, 1) = '1') and (CopyStr(TRN, 14, 2) = '03'));
    end;

    procedure GetBuyerValue(PostedValue: Text; CustomerValue: Text): Text
    begin
        if DelChr(PostedValue, '=', ' ') <> '' then
            exit(PostedValue);
        exit(CustomerValue);
    end;

    local procedure ValidateUnpostedSalesDocument(SalesHeader: Record "Sales Header"; var Errors: List of [Text])
    var
        CompanyInformation: Record "Company Information";
        Customer: Record Customer;
        Item: Record Item;
        SalesLine: Record "Sales Line";
        LineGross: Decimal;
        LineNet: Decimal;
        ExportableCount: Integer;
        LineCount: Integer;
        CheckItemNo: Code[20];
        CheckUoMCode: Code[10];
        IsGoods: Boolean;
        AllowBlankUoM: Boolean;
        IsForeignBuyer: Boolean;
        IsExport: Boolean;
        IsExportCandidate: Boolean;
        ValidateTaxCategory: Boolean;
        BuyerTRN: Text;
        BuyerName: Text;
        BuyerAddress: Text;
        BuyerAddress2: Text;
        BuyerCity: Text;
        BuyerState: Text;
        BuyerCountryCode: Code[10];
    begin
        Clear(LineErrors);
        SalesHeader.CalcFields(Amount, "Amount Including VAT");
        if CompanyInformation.Get() then
            CheckParty(Errors, SellerLbl, CompanyInformation."VAT Registration No.", CompanyInformation.Name, CompanyInformation.Address, CompanyInformation."Address 2", CompanyInformation.City, CompanyInformation.County, CompanyInformation."Country/Region Code", true, false)
        else
            AddError(Errors, MissingCompanyInformationErr);
        // buyer data: document first, bill-to customer when the document field is empty
        if not Customer.Get(SalesHeader."Bill-to Customer No.") then
            Clear(Customer);
        BuyerTRN := GetBuyerTRN(SalesHeader."VAT Registration No.", SalesHeader."Bill-to Customer No.");
        BuyerName := GetBuyerValue(SalesHeader."Bill-to Name", Customer.Name);
        BuyerAddress := GetBuyerValue(SalesHeader."Bill-to Address", Customer.Address);
        BuyerAddress2 := GetBuyerValue(SalesHeader."Bill-to Address 2", Customer."Address 2");
        BuyerCity := GetBuyerValue(SalesHeader."Bill-to City", Customer.City);
        BuyerCountryCode := GetBuyerCountryCode(SalesHeader."Bill-to Country/Region Code", Customer."Country/Region Code");
        BuyerState := GetBuyerCounty(SalesHeader."Bill-to County", Customer.County, BuyerCountryCode);

        ValidateTaxCategory := SalesHeader."Document Type" = SalesHeader."Document Type"::Invoice;
        ClassifySalesDocument(BuyerCountryCode, SalesHeader."Amount Including VAT" - SalesHeader.Amount, IsForeignBuyer, IsExport);
        IsExportCandidate := IsExport;
        if ValidateTaxCategory then
            IsExportCandidate := IsExportCandidate or (IsForeignBuyer and (SalesHeader."Amount Including VAT" = SalesHeader.Amount));
        CheckParty(Errors, BuyerLbl, BuyerTRN, BuyerName, BuyerAddress, BuyerAddress2, BuyerCity, BuyerState, BuyerCountryCode, false, IsForeignBuyer);
        CheckCurrency(Errors, SalesHeader."Currency Code", SalesHeader."Currency Factor");
        CheckBankAccount(Errors, SalesHeader."Company Bank Account Code");
        CheckPaymentMeans(Errors, SalesHeader."Payment Method Code", SalesHeader."Bill-to Customer No.");

        SalesLine.SetRange("Document Type", SalesHeader."Document Type");
        SalesLine.SetRange("Document No.", SalesHeader."No.");
        SalesLine.SetFilter(Type, '<>%1', SalesLine.Type::" ");
        SalesLine.SetFilter(Quantity, '<>0');
        if SalesLine.FindSet() then
            repeat
                LineCount += 1;
                GetLineCheckValues(SalesLine.Type, SalesLine."No.", SalesLine."Description 2", SalesLine."Unit of Measure Code", CheckItemNo, CheckUoMCode, IsGoods, AllowBlankUoM);
                ValidateLine(Errors, SalesHeader."No.", SalesLine."Line No.", SalesLine.Description, CheckUoMCode, AllowBlankUoM, SalesLine."VAT Bus. Posting Group", SalesLine."VAT Prod. Posting Group", SalesLine."VAT %", SalesLine.Amount, SalesLine."Amount Including VAT", SalesLine."Inv. Discount Amount", CheckItemNo, IsGoods, ValidateTaxCategory, ValidateTaxCategory, IsExportCandidate, false, IsForeignBuyer, IsExportableSalesLine(SalesLine, Item), LineNet, LineGross, ExportableCount);
            until SalesLine.Next() = 0
        else
            AddError(Errors, NoLinesErr);

        if (LineCount > 0) and (ExportableCount = 0) then
            AddError(Errors, NoLinesErr);
        CheckTotals(Errors, SalesHeader.Amount, SalesHeader."Amount Including VAT", LineNet, LineGross);
    end;

    local procedure CheckParty(var Errors: List of [Text]; PartyName: Text; RawTRN: Text; PartyDisplayName: Text; Address: Text; Address2: Text; City: Text; State: Text; CountryCode: Code[10]; IsSeller: Boolean; IsForeignBuyer: Boolean)
    var
        Country: Record "Country/Region";
        NormalizedState: Text;
        TRN: Text;
    begin
        TRN := DelChr(RawTRN, '=', ' -');
        // PINT AE ibr-132-ae: 15 digits, starting with 1 and ending with 03
        if not IsForeignBuyer and not IsValidUAETrn(TRN) then
            AddError(Errors, StrSubstNo(InvalidTRNErr, PartyName));
        if DelChr(PartyDisplayName, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingFieldErr, 'Name', PartyName));
        if DelChr(Address + Address2, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingFieldErr, 'Address', PartyName));
        if DelChr(City, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingFieldErr, 'City', PartyName));
        if not Country.Get(CountryCode) or (Country."ISO Code" = '') then
            AddError(Errors, StrSubstNo(InvalidCountryErr, PartyName))
        else begin
            if (Country."ISO Code" <> 'AE') and IsSeller then
                AddError(Errors, NonAESellerErr);
            if IsSeller or (Country."ISO Code" = 'AE') then begin
                NormalizedState := UpperCase(DelChr(State, '<>', ' '));
                if not (NormalizedState in ['AUH', 'DXB', 'SHJ', 'AJM', 'UAQ', 'RAK', 'FUJ']) then
                    AddError(Errors, StrSubstNo(InvalidEmirateErr, PartyName, State));
            end;
        end;
    end;

    local procedure CheckCurrency(var Errors: List of [Text]; CurrencyCode: Code[10]; CurrencyFactor: Decimal)
    var
        Currency: Record Currency;
        GeneralLedgerSetup: Record "General Ledger Setup";
    begin
        if not GeneralLedgerSetup.Get() then begin
            AddError(Errors, MissingGLSetupErr);
            exit;
        end;

        if CurrencyCode = '' then begin
            if GeneralLedgerSetup."LCY Code" = '' then
                AddError(Errors, MissingLCYErr);
        end else begin
            if not Currency.Get(CurrencyCode) or (Currency."ISO Code" = '') then
                AddError(Errors, InvalidCurrencyErr);
            if CurrencyFactor = 0 then
                AddError(Errors, InvalidCurrencyFactorErr);
        end;
    end;

    local procedure CheckBankAccount(var Errors: List of [Text]; BankAccountCode: Code[20])
    var
        BankAccount: Record "Bank Account";
    begin
        if BankAccountCode = '' then
            exit;
        if not BankAccount.Get(BankAccountCode) then
            AddError(Errors, StrSubstNo(MissingBankAccountErr, BankAccountCode));
    end;

    local procedure ValidateLine(var Errors: List of [Text]; DocumentNo: Code[20]; LineNo: Integer; Description: Text; UoMCode: Code[10]; IsGLAccount: Boolean; VATBusPostingGroup: Code[20]; VATProdPostingGroup: Code[20]; VATPercent: Decimal; Amount: Decimal; AmountIncludingVAT: Decimal; InvoiceDiscountAmount: Decimal; ItemNo: Code[20]; IsGoods: Boolean; ValidateTaxCategory: Boolean; CheckExportLineVATAmount: Boolean; IsExportCandidate: Boolean; IsPostedDocument: Boolean; IsForeignBuyer: Boolean; IsExportable: Boolean; var LineNet: Decimal; var LineGross: Decimal; var ExportableCount: Integer)
    var
        Item: Record Item;
        UnitOfMeasure: Record "Unit of Measure";
        VATClause: Record "VAT Clause";
        VATPostingSetup: Record "VAT Posting Setup";
        ExpectedTaxCategory: Code[10];
        VATClauseCode: Code[20];
        ClauseCountry: Text[10];
        HSCode: Text;
    begin
        CurrentLineNo := LineNo;
        if DelChr(Description, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingFieldErr, 'Description', StrSubstNo('Line %1', LineNo)));
        if InvoiceDiscountAmount <> 0 then
            AddError(Errors, StrSubstNo(InvoiceDiscountErr, LineNo));
        if UoMCode = '' then begin
            if not IsGLAccount then
                AddError(Errors, StrSubstNo(MissingUoMErr, LineNo));
        end else
            if not UnitOfMeasure.Get(UoMCode) or (UnitOfMeasure."International Standard Code" = '') then
                AddError(Errors, StrSubstNo(UoMNoIntlCodeErr, UoMCode));
        if not IsPostedDocument and ValidateTaxCategory and not IsExportCandidate and not TryGetExpectedTaxCategoryCode(VATPercent, ExpectedTaxCategory) then
            AddError(Errors, StrSubstNo(UnsupportedVATPercentErr, DocumentNo, LineNo, VATPercent));
        if not IsPostedDocument and CheckExportLineVATAmount and IsExportCandidate and (AmountIncludingVAT <> Amount) then
            AddError(Errors, StrSubstNo(ExportLineVATAmountErr, DocumentNo, LineNo, AmountIncludingVAT - Amount));
        if not VATPostingSetup.Get(VATBusPostingGroup, VATProdPostingGroup) then
            AddError(Errors, StrSubstNo(InvalidVATSetupErr, DocumentNo, LineNo, VATBusPostingGroup, VATProdPostingGroup))
        else begin
            if IsPostedDocument then begin
                if IsForeignBuyer then
                    ClauseCountry := 'Export'
                else
                    ClauseCountry := 'AE';
                if VATPercent < 0 then
                    AddError(Errors, StrSubstNo(InvalidPostedVATPercentErr, DocumentNo, LineNo, VATPercent))
                else
                    if VATPercent > 0 then begin
                        if VATPostingSetup."Tax Category" = '' then
                            AddError(Errors, StrSubstNo(MissingTaxCategoryErr, DocumentNo, LineNo));
                    end else begin
                        if not TryGetConfiguredZeroVATClauseCode(IsForeignBuyer, VATClauseCode) then
                            AddError(Errors, StrSubstNo(MissingConfiguredVATClauseErr, DocumentNo, LineNo, ClauseCountry))
                        else
                            if not VATClause.Get(VATClauseCode) then
                                AddError(Errors, StrSubstNo(InvalidConfiguredVATClauseErr, DocumentNo, LineNo, VATClauseCode))
                            else
                                if DelChr(VATClause.Description, '<>', ' ') = '' then
                                    AddError(Errors, StrSubstNo(MissingVATClauseDescriptionErr, DocumentNo, LineNo, VATClauseCode));
                    end;
            end else
                if IsExportCandidate then begin
                    if ValidateTaxCategory then
                        if VATPostingSetup."Tax Category" = '' then
                            AddError(Errors, StrSubstNo(MissingTaxCategoryErr, DocumentNo, LineNo))
                        else
                            if not (VATPostingSetup."Tax Category" in ['S', 'Z']) then
                                AddError(Errors, StrSubstNo(InvalidExportTaxCategoryErr, DocumentNo, LineNo, VATPostingSetup."Tax Category"));
                    if (VATPostingSetup."Tax Category" = 'Z') and (VATPostingSetup."VAT Clause Code" = '') then
                        AddError(Errors, StrSubstNo(MissingExportVATClauseErr, DocumentNo, LineNo));
                end else begin
                    if ValidateTaxCategory then
                        if VATPostingSetup."Tax Category" = '' then
                            AddError(Errors, StrSubstNo(MissingTaxCategoryErr, DocumentNo, LineNo))
                        else
                            if (ExpectedTaxCategory <> '') and (VATPostingSetup."Tax Category" <> ExpectedTaxCategory) then
                                AddError(Errors, StrSubstNo(InvalidTaxCategoryForVATRateErr, DocumentNo, LineNo, VATPostingSetup."Tax Category", ExpectedTaxCategory, VATPercent));
                end;
        end;
        if IsGoods then
            if not Item.Get(ItemNo) then
                AddError(Errors, StrSubstNo(MissingItemErr, ItemNo))
            else
                if Item.Type <> Item.Type::Service then begin
                    HSCode := DelChr(Item."Tariff No.", '=', '.');
                    if HSCode = '' then
                        AddError(Errors, StrSubstNo(MissingHSCodeErr, ItemNo))
                    else
                        if DelChr(HSCode, '=', '0123456789') <> '' then
                            AddError(Errors, StrSubstNo(InvalidHSCodeErr, ItemNo));
                end;
        if not IsExportable then
            AddError(Errors, StrSubstNo(UnsupportedLineErr, LineNo))
        else
            ExportableCount += 1;
        LineNet += Amount;
        LineGross += AmountIncludingVAT;
        CurrentLineNo := 0;
    end;

    // How a sales line is sent to Infinite (used by the validator and the JSON builder):
    //  - Item line: goods, using the line's item.
    //  - G/L Account line with the "Sales Product G/L" from E-Invoice Setup, and Description 2
    //    holding an item number that exists (not a Service item): goods, using that item.
    //  - Any other G/L Account line: service.
    // Returns true for goods; Item then holds the item to take the HS code and unit from.
    procedure GetGoodsItem(LineType: Enum "Sales Line Type"; LineNo: Code[20]; Description2: Text; var Item: Record Item): Boolean
    var
        Setup: Record "I2I E-Invoice Setup";
        ItemNo: Code[20];
    begin
        Clear(Item);
        case LineType of
            LineType::Item:
                exit(Item.Get(LineNo));
            LineType::"G/L Account":
                begin
                    Description2 := DelChr(Description2, '<>', ' ');
                    if (Description2 = '') or (StrLen(Description2) > MaxStrLen(ItemNo)) then
                        exit(false);
                    if not Setup.Get() then
                        exit(false);
                    if (Setup."I2I Sales Product G/L" = '') or (LineNo <> Setup."I2I Sales Product G/L") then
                        exit(false);
                    ItemNo := CopyStr(UpperCase(Description2), 1, MaxStrLen(ItemNo));
                    if not Item.Get(ItemNo) then begin
                        Clear(Item);
                        exit(false);
                    end;
                    if Item.Type = Item.Type::Service then begin
                        Clear(Item);
                        exit(false);
                    end;
                    exit(true);
                end;
        end;
        exit(false);
    end;

    // unit of measure for goods taken from the item master: Sales Unit of Measure, else Base Unit of Measure
    procedure GetItemUoMCode(Item: Record Item): Code[10]
    begin
        if Item."Sales Unit of Measure" <> '' then
            exit(Item."Sales Unit of Measure");
        exit(Item."Base Unit of Measure");
    end;

    // values ValidateLine checks for a line: for a Sales Product G/L line sent as goods,
    // the item number and unit of measure come from the item in Description 2
    local procedure GetLineCheckValues(LineType: Enum "Sales Line Type"; LineNo: Code[20]; Description2: Text; LineUoMCode: Code[10]; var CheckItemNo: Code[20]; var CheckUoMCode: Code[10]; var IsGoods: Boolean; var AllowBlankUoM: Boolean)
    var
        GoodsItem: Record Item;
    begin
        CheckItemNo := LineNo;
        CheckUoMCode := LineUoMCode;
        IsGoods := LineType = LineType::Item;
        AllowBlankUoM := LineType = LineType::"G/L Account";
        if LineType <> LineType::"G/L Account" then
            exit;
        if not GetGoodsItem(LineType, LineNo, Description2, GoodsItem) then
            exit;
        CheckItemNo := GoodsItem."No.";
        CheckUoMCode := GetItemUoMCode(GoodsItem);
        IsGoods := true;
        AllowBlankUoM := false;
    end;

    local procedure IsExportableInvoiceLine(Line: Record "Sales Invoice Line"; var Item: Record Item): Boolean
    begin
        case Line.Type of
            Line.Type::Item:
                exit(Item.Get(Line."No.") and (Item.Type <> Item.Type::Service));
            Line.Type::"G/L Account":
                exit(true);
        end;
        exit(false);
    end;

    local procedure IsExportableCreditMemoLine(Line: Record "Sales Cr.Memo Line"; var Item: Record Item): Boolean
    begin
        case Line.Type of
            Line.Type::Item:
                exit(Item.Get(Line."No.") and (Item.Type <> Item.Type::Service));
            Line.Type::"G/L Account":
                exit(true);
        end;
        exit(false);
    end;

    local procedure IsExportableSalesLine(Line: Record "Sales Line"; var Item: Record Item): Boolean
    begin
        case Line.Type of
            Line.Type::Item:
                exit(Item.Get(Line."No.") and (Item.Type <> Item.Type::Service));
            Line.Type::"G/L Account":
                exit(true);
        end;
        exit(false);
    end;

    local procedure CheckTotals(var Errors: List of [Text]; HeaderNet: Decimal; HeaderGross: Decimal; LineNet: Decimal; LineGross: Decimal)
    begin
        if (Round(HeaderNet - LineNet, 0.01) <> 0) or (Round(HeaderGross - LineGross, 0.01) <> 0) OR (Round(HeaderGross - HeaderNet - (LineGross - LineNet), 0.01) <> 0) then
            AddError(Errors, TotalsMismatchErr);
    end;

    local procedure CheckPaymentMeans(var Errors: List of [Text]; DocumentPaymentMethodCode: Code[10]; BillToCustomerNo: Code[20])
    var
        PaymentMethod: Record "Payment Method";
        PaymentMethodCode: Code[10];
    begin
        // PINT AE ibr-191-ae: invoices need a payment means code; credit notes are exempt, so credit memos do not call this
        PaymentMethodCode := GetPaymentMethodCode(DocumentPaymentMethodCode, BillToCustomerNo);
        if PaymentMethodCode = '' then begin
            AddError(Errors, MissingPaymentMethodErr);
            exit;
        end;
        if not PaymentMethod.Get(PaymentMethodCode) or (PaymentMethod."Payment Means Code" = '') then
            AddError(Errors, StrSubstNo(MissingPaymentMeansErr, PaymentMethodCode));
    end;

    local procedure CheckDeliveryInformation(var Errors: List of [Text]; DocumentNo: Code[20]; ShipToAddress: Text; ShipToCity: Text; ShipToCounty: Text; ShipToCountryRegionCode: Code[10]; IsExport: Boolean)
    var
        Country: Record "Country/Region";
    begin
        if not IsExport then
            exit;
        if ShipToCountryRegionCode = '' then begin
            AddError(Errors, StrSubstNo(MissingDeliveryCountryErr, DocumentNo));
            exit;
        end;
        if not Country.Get(ShipToCountryRegionCode) or (Country."ISO Code" = '') then begin
            AddError(Errors, StrSubstNo(InvalidDeliveryCountryErr, DocumentNo, ShipToCountryRegionCode));
            exit;
        end;
        if Country."ISO Code" = 'AE' then
            exit;
        if DelChr(ShipToAddress, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingDeliveryFieldErr, DocumentNo, 'Address'));
        if DelChr(ShipToCity, '<>', ' ') = '' then
            AddError(Errors, StrSubstNo(MissingDeliveryFieldErr, DocumentNo, 'City'));
    end;

    local procedure CheckInvoicePaymentAccountIdentifier(var Errors: List of [Text]; DocumentNo: Code[20]; PaymentMethodCode: Code[10]; CompanyBankAccountCode: Code[20]; CompanyInformationIBAN: Text)
    var
        BankAccount: Record "Bank Account";
        PaymentMethod: Record "Payment Method";
    begin
        if (PaymentMethodCode = '') or not PaymentMethod.Get(PaymentMethodCode) then
            exit;
        if PaymentMethod."Payment Means Code" <> '30' then
            exit;
        if CompanyBankAccountCode <> '' then
            if BankAccount.Get(CompanyBankAccountCode) and (BankAccount.IBAN <> '') then
                exit;
        if CompanyInformationIBAN <> '' then
            exit;
        AddError(Errors, StrSubstNo(MissingPaymentAccountIdentifierErr, DocumentNo));
    end;

    procedure GetLineErrors(var Result: Dictionary of [Integer, Text])
    var
        LineNo: Integer;
    begin
        Clear(Result);
        foreach LineNo in LineErrors.Keys() do
            Result.Add(LineNo, LineErrors.Get(LineNo));
    end;

    local procedure AddLineError(LineNo: Integer; ErrorText: Text)
    var
        ExistingText: Text;
    begin
        if LineErrors.Get(LineNo, ExistingText) then
            LineErrors.Set(LineNo, ExistingText + '; ' + ErrorText)
        else
            LineErrors.Add(LineNo, ErrorText);
    end;

    local procedure AddError(var Errors: List of [Text]; ErrorText: Text)
    begin
        // per line every error is kept, even when the overall list already has it from another line
        if CurrentLineNo <> 0 then
            AddLineError(CurrentLineNo, ErrorText);
        // the same item on several lines should be reported once
        if not Errors.Contains(ErrorText) then
            Errors.Add(ErrorText);
    end;
}
