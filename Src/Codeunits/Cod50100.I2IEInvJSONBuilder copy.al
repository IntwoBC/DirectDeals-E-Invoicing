// codeunit 50150 "I2I E-Inv. JSON Builder"
// {
//     // Validates and builds JSON for posted invoices and credit memos.
//     // Unsupported document types return an empty string.
//     trigger OnRun()
//     begin
//     end;

//     procedure BuildJSON(DocumentNo: Code[20]; DocumentType: Enum "Sales Document Type"): Text
//     begin
//         case DocumentType of
//             DocumentType::"Credit Memo":
//                 exit(BuildCrMemoJSON(DocumentNo));
//             DocumentType::Invoice:
//                 exit(BuildInvoiceJSON(DocumentNo));
//             else
//                 exit('');
//         end;
//     end;

//     procedure BuildInvoiceJSON(DocumentNo: Code[20]): Text
//     var
//         Errors: List of [Text];
//         Validator: Codeunit "I2I E-Invoice Validator";
//         BankAccount: Record "Bank Account";
//         BillToCustomer: Record Customer;
//         CompanyInformation: Record "Company Information";
//         Currency: Record Currency;
//         GLSetup: Record "General Ledger Setup";
//         Item: Record Item;
//         PaymentTerms: Record "Payment Terms";
//         SellToCustomer: Record Customer;
//         VATPostingSetup: Record "VAT Posting Setup";
//         SalesInvoiceHeader: Record "Sales Invoice Header";
//         SalesInvoiceLine: Record "Sales Invoice Line";
//         UnitofMeasure: Record "Unit of Measure";
//         VATAmountLine: Record "VAT Amount Line" temporary;
//         LinesArray: JsonArray;
//         SubArray: JsonArray;
//         AllowancesObject: JsonObject;
//         InvoiceDetailObject: JsonObject;
//         InvoiceHeaderObj: JsonObject;
//         InvoiceObject: JsonObject;
//         ItemObject: JsonObject;
//         MainObject: JsonObject;
//         PartyBuyerObject: JsonObject;
//         PartyObject: JsonObject;
//         PartySellerObject: JsonObject;
//         SubObject: JsonObject;
//         SummaryObject: JsonObject;
//         TaxObject: JsonObject;
//         InvoiceIssueDate: Text[100];
//         CurrencyISO: Code[10];
//         BuyerCountryISO: Code[10];
//         SellerCountryISO: Code[10];
//         BuyerTRN: Text;
//         BuyerRegisteredName: Text;
//         BuyerName: Text;
//         BuyerRegistrationNumber: Text;
//         BuyerAddress: Text;
//         BuyerAddress2: Text;
//         BuyerCity: Text;
//         BuyerPostCode: Text;
//         BuyerState: Text;
//         BuyerCountryRegionCode: Code[10];
//         BuyerContactName: Text;
//         BuyerPhone: Text;
//         BuyerEmail: Text;
//         JSONText: Text;
//     begin
//         if not Validator.ValidateInvoice(DocumentNo, Errors) then
//             Error(JSONValidationFailedErr, Validator.FormatValidationErrors(Errors));

//         SalesInvoiceHeader.Get(DocumentNo);
//         GLSetup.Get();
//         CompanyInformation.Get();
//         if SalesInvoiceHeader."Bill-to Customer No." <> '' then
//             BillToCustomer.Get(SalesInvoiceHeader."Bill-to Customer No.");
//         if SalesInvoiceHeader."Sell-to Customer No." <> '' then
//             SellToCustomer.Get(SalesInvoiceHeader."Sell-to Customer No.");
//         BuyerTRN := Validator.GetBuyerTRN(SalesInvoiceHeader."VAT Registration No.", SalesInvoiceHeader."Bill-to Customer No.");
//         BuyerRegisteredName := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Name", BillToCustomer.Name);
//         BuyerName := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Name 2", BillToCustomer."Name 2");
//         BuyerRegistrationNumber := Validator.GetBuyerValue(SalesInvoiceHeader."Registration Number", BillToCustomer."Registration Number");
//         BuyerAddress := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Address", BillToCustomer.Address);
//         BuyerAddress2 := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Address 2", BillToCustomer."Address 2");
//         BuyerCity := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to City", BillToCustomer.City);
//         BuyerPostCode := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Post Code", BillToCustomer."Post Code");
//         BuyerState := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to County", BillToCustomer.County);
//         BuyerCountryRegionCode := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Country/Region Code", BillToCustomer."Country/Region Code");
//         BuyerContactName := Validator.GetBuyerValue(SalesInvoiceHeader."Bill-to Contact", BillToCustomer.Contact);
//         BuyerPhone := Validator.GetBuyerValue(SalesInvoiceHeader."Sell-to Phone No.", SellToCustomer."Phone No.");
//         BuyerEmail := Validator.GetBuyerValue(SalesInvoiceHeader."Sell-to E-Mail", SellToCustomer."E-Mail");
//         InvoiceIssueDate := FormatInvoiceIssueDate(SalesInvoiceHeader."Posting Date", SalesInvoiceHeader.SystemCreatedAt);
//         BuyerCountryISO := GetCountryISOCode(SalesInvoiceHeader."No.", 'Buyer', BuyerCountryRegionCode);
//         if BuyerCountryISO <> 'AE' then
//             Error('Internal check failed: buyer country validation was bypassed for invoice %1.', SalesInvoiceHeader."No.");

//         SalesInvoiceHeader.CalcFields("Amount Including VAT", Amount);
//         InvoiceHeaderObj.Add('InvoiceNumber', SalesInvoiceHeader."No.");
//         InvoiceHeaderObj.Add('GovernmentDocumentNumber', LowerCase(DelChr(Format(SalesInvoiceHeader.SystemId), '=', '{}')));
//         InvoiceHeaderObj.Add('TransactionType', '00000000');
//         InvoiceHeaderObj.Add('InvoicePurposeCoded', 'O');
//         InvoiceHeaderObj.Add('InvoiceIssueDate', InvoiceIssueDate);
//         if SalesInvoiceHeader."Due Date" <> 0D then
//             InvoiceHeaderObj.Add('InvoiceDueDate', Format(SalesInvoiceHeader."Due Date", 0, '<Year4>-<Month,2>-<Day,2>'));
//         if SalesInvoiceHeader."VAT Reporting Date" <> 0D then
//             InvoiceHeaderObj.Add('TaxPointDate', Format(SalesInvoiceHeader."VAT Reporting Date", 0, '<Year4>-<Month,2>-<Day,2>'));

//         if SalesInvoiceHeader."Currency Code" <> '' then begin
//             if not Currency.Get(SalesInvoiceHeader."Currency Code") then
//                 Error('Internal check failed: currency validation was bypassed for invoice %1.', SalesInvoiceHeader."No.");
//             if Currency."ISO Code" = '' then
//                 Error('Internal check failed: currency validation was bypassed for invoice %1.', SalesInvoiceHeader."No.");
//             CurrencyISO := Currency."ISO Code";
//         end else
//             CurrencyISO := GLSetup."LCY Code";
//         InvoiceHeaderObj.Add('InvoiceCurrencyCoded', CurrencyISO);

//         if SalesInvoiceHeader."Your Reference" <> '' then
//             InvoiceHeaderObj.Add('InvIdInCustomerSys', SalesInvoiceHeader."Your Reference");

//         if (SalesInvoiceHeader."Payment Terms Code" <> '') and PaymentTerms.Get(SalesInvoiceHeader."Payment Terms Code") then
//             AddTextIfNotBlank(InvoiceHeaderObj, 'PaymentTermsNote', PaymentTerms.Description);

//         Clear(SubObject);
//         if SalesInvoiceHeader."Currency Code" <> '' then begin
//             InvoiceHeaderObj.Add('TaxCurrencyCoded', GLSetup."LCY Code");
//             if SalesInvoiceHeader."Currency Factor" <> 0 then begin
//                 Clear(SubObject);
//                 SubObject.Add('CalculationRate', 1 / SalesInvoiceHeader."Currency Factor");
//                 InvoiceHeaderObj.Add('TaxExchangeRate', SubObject);
//             end else
//                 Error('Internal check failed: currency factor validation was bypassed for invoice %1.', SalesInvoiceHeader."No.");
//         end;

//         Clear(SubObject);
//         if SalesInvoiceHeader."Company Bank Account Code" <> '' then begin
//             if not BankAccount.Get(SalesInvoiceHeader."Company Bank Account Code") then
//                 Error('Internal check failed: bank account %1 on invoice %2 does not exist.', SalesInvoiceHeader."Company Bank Account Code", SalesInvoiceHeader."No.");
//             AddTextIfNotBlank(SubObject, 'AccountID', BankAccount.IBAN);
//             AddTextIfNotBlank(SubObject, 'AccountName', BankAccount.Name);
//             AddTextIfNotBlank(SubObject, 'BranchID', BankAccount."SWIFT Code");
//         end else begin
//             AddTextIfNotBlank(SubObject, 'AccountID', CompanyInformation.IBAN);
//             AddTextIfNotBlank(SubObject, 'AccountName', CompanyInformation.Name);
//             AddTextIfNotBlank(SubObject, 'BranchID', CompanyInformation."SWIFT Code");
//         end;
//         if SubObject.Keys().Count() > 0 then
//             InvoiceHeaderObj.Add('PayeeFinancialAccount', SubObject);
//         Clear(SubObject);

//         PartySellerObject.Add('TaxID', GetCleanTRN(SalesInvoiceHeader."No.", 'Seller', CompanyInformation."VAT Registration No."));
//         SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesInvoiceHeader."No.", 'Seller', CompanyInformation."VAT Registration No."), 1, 10));
//         SubObject.Add('SchemeID', '0235');
//         PartySellerObject.Add('UBLEndpoint', SubObject);
//         AddTextIfNotBlank(PartySellerObject, 'RegisteredName', CompanyInformation.Name);
//         AddTextIfNotBlank(PartySellerObject, 'Name', CompanyInformation."Name 2");
//         AddTextIfNotBlank(PartySellerObject, 'NationalIdentificationNr', CompanyInformation."Registration No.");
//         AddTextIfNotBlank(PartySellerObject, 'Street', CompanyInformation.Address + ' ' + CompanyInformation."Address 2");
//         AddTextIfNotBlank(PartySellerObject, 'City', CompanyInformation.City);
//         AddTextIfNotBlank(PartySellerObject, 'PostalCode', CompanyInformation."Post Code");
//         AddTextIfNotBlank(PartySellerObject, 'State', NormalizeEmirateCode(CompanyInformation.County));
//         SellerCountryISO := GetCountryISOCode(SalesInvoiceHeader."No.", 'Seller', CompanyInformation."Country/Region Code");
//         if SellerCountryISO <> 'AE' then
//             Error('Internal check failed: seller country validation was bypassed for invoice %1.', SalesInvoiceHeader."No.");
//         PartySellerObject.Add('Country', SellerCountryISO);
//         CheckEmirate(SalesInvoiceHeader."No.", 'Seller', SellerCountryISO, CompanyInformation.County);
//         AddTextIfNotBlank(PartySellerObject, 'ContactName', CompanyInformation.Name);
//         AddTextIfNotBlank(PartySellerObject, 'ContactNumber', CompanyInformation."Phone No.");
//         AddTextIfNotBlank(PartySellerObject, 'ContactEmail', CompanyInformation."E-Mail");
//         PartyObject.Add('SellerParty', PartySellerObject);

//         Clear(SubObject);
//         PartyBuyerObject.Add('TaxID', GetCleanTRN(SalesInvoiceHeader."No.", 'Buyer', BuyerTRN));
//         SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesInvoiceHeader."No.", 'Buyer', BuyerTRN), 1, 10));
//         SubObject.Add('SchemeID', '0235');
//         PartyBuyerObject.Add('UBLEndpoint', SubObject);
//         AddTextIfNotBlank(PartyBuyerObject, 'RegisteredName', BuyerRegisteredName);
//         AddTextIfNotBlank(PartyBuyerObject, 'Name', BuyerName);
//         AddTextIfNotBlank(PartyBuyerObject, 'NationalIdentificationNr', BuyerRegistrationNumber);
//         AddTextIfNotBlank(PartyBuyerObject, 'Street', BuyerAddress + ' ' + BuyerAddress2);
//         AddTextIfNotBlank(PartyBuyerObject, 'City', BuyerCity);
//         AddTextIfNotBlank(PartyBuyerObject, 'PostalCode', BuyerPostCode);
//         AddTextIfNotBlank(PartyBuyerObject, 'State', NormalizeEmirateCode(BuyerState));
//         PartyBuyerObject.Add('Country', BuyerCountryISO);
//         CheckEmirate(SalesInvoiceHeader."No.", 'Buyer', BuyerCountryISO, BuyerState);
//         AddTextIfNotBlank(PartyBuyerObject, 'ContactName', BuyerContactName);
//         AddTextIfNotBlank(PartyBuyerObject, 'ContactNumber', BuyerPhone);
//         AddTextIfNotBlank(PartyBuyerObject, 'ContactEmail', BuyerEmail);
//         PartyObject.Add('BuyerParty', PartyBuyerObject);

//         SalesInvoiceLine.SetRange("Document No.", SalesInvoiceHeader."No.");
//         SalesInvoiceLine.SetFilter(Type, '<>%1', SalesInvoiceLine.Type::" ");
//         SalesInvoiceLine.SetFilter(Quantity, '<>0');
//         if SalesInvoiceLine.FindSet() then begin
//             repeat
//                 Clear(ItemObject);
//                 Clear(SubArray);
//                 Clear(SubObject);
//                 Clear(AllowancesObject);
//                 Clear(Item);
//                 ItemObject.Add('ItemNum', SalesInvoiceLine."Line No." div 10000);
//                 ItemObject.Add('Name', SalesInvoiceLine.Description);
//                 ItemObject.Add('QuantityValue', SalesInvoiceLine.Quantity);
//                 if (SalesInvoiceLine.Type = SalesInvoiceLine.Type::"G/L Account") and (SalesInvoiceLine."Unit of Measure Code" = '') then
//                     ItemObject.Add('UnitOfMeasure', 'C62')
//                 else begin
//                     if not UnitofMeasure.Get(SalesInvoiceLine."Unit of Measure Code") or (UnitofMeasure."International Standard Code" = '') then
//                         Error('Internal check failed: unit of measure validation was bypassed for invoice %1 line %2.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.");
//                     ItemObject.Add('UnitOfMeasure', UnitofMeasure."International Standard Code");
//                 end;
//                 ItemObject.Add('UnitPriceValue', SalesInvoiceLine."Unit Price" - SalesInvoiceLine."Line Discount Amount" / SalesInvoiceLine.Quantity);
//                 ItemObject.Add('MonetaryUnitOfMeasureBase', 1);
//                 ItemObject.Add('MonetaryNetValue', SalesInvoiceLine."Line Amount");
//                 ItemObject.Add('MonetaryGrossValue', SalesInvoiceLine."Amount Including VAT");
//                 ItemObject.Add('TaxAmount', SalesInvoiceLine."Amount Including VAT" - SalesInvoiceLine."Line Amount");
//                 if not VATPostingSetup.Get(SalesInvoiceLine."VAT Bus. Posting Group", SalesInvoiceLine."VAT Prod. Posting Group") then
//                     Error('Internal check failed: VAT Posting Setup validation was bypassed for invoice %1 line %2.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.");
//                 ItemObject.Add('TaxCategoryCoded', VATPostingSetup."Tax Category");
//                 ItemObject.Add('TaxPercent', SalesInvoiceLine."VAT %");
//                 if SalesInvoiceLine."VAT %" = 0 then
//                     AddTextIfNotBlank(ItemObject, 'LineExemptionReasonCode', VATPostingSetup."VAT Clause Code");
//                 if SalesInvoiceLine.Type = SalesInvoiceLine.Type::Item then begin
//                     ItemObject.Add('ItemCategory', 'G');
//                     ItemObject.Add('SellerItemID', SalesInvoiceLine."No.");
//                     if not Item.Get(SalesInvoiceLine."No.") or (DelChr(Item."Tariff No.", '=', '.') = '') then
//                         Error('Internal check failed: item tariff validation was bypassed for invoice %1 line %2.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.");
//                     AddTextIfNotBlank(ItemObject, 'HarmonisedSystemID', DelChr(Item."Tariff No.", '=', '.'));
//                 end else
//                     if SalesInvoiceLine.Type = SalesInvoiceLine.Type::"G/L Account" then
//                         ItemObject.Add('ItemCategory', 'S')
//                     else
//                         Error('Internal check failed: supported line validation was bypassed for invoice %1 line %2.', SalesInvoiceHeader."No.", SalesInvoiceLine."Line No.");
//                 SubObject.Add('ModificationTypeCode', false);
//                 SubObject.Add('MonetaryNetAmountChange', SalesInvoiceLine."Line Discount Amount" / SalesInvoiceLine.Quantity);
//                 SubObject.Add('MonetaryNetBaseAmount', SalesInvoiceLine."Unit Price");
//                 SubArray.Add(SubObject);
//                 AllowancesObject.Add('Item', SubArray);
//                 ItemObject.Add('AllowancesAndCharges', AllowancesObject);
//                 LinesArray.Add(ItemObject);
//             until SalesInvoiceLine.Next() = 0;
//         end;
//         InvoiceDetailObject.Add('Item', LinesArray);
//         SummaryObject.Add('LinesNetValue', SalesInvoiceHeader.Amount);
//         SummaryObject.Add('NetValue', SalesInvoiceHeader.Amount);
//         SummaryObject.Add('TaxValue', SalesInvoiceHeader."Amount Including VAT" - SalesInvoiceHeader.Amount);
//         SummaryObject.Add('GrossValue', SalesInvoiceHeader."Amount Including VAT");
//         SummaryObject.Add('AmountPayable', SalesInvoiceHeader."Amount Including VAT");
//         SummaryObject.Add('TaxIndicator', SalesInvoiceHeader."Prices Including VAT");
//         SalesInvoiceLine.CalcVATAmountLines(SalesInvoiceHeader, VATAmountLine);
//         TaxObject := BuildTaxSummary(VATAmountLine, CurrencyISO, GLSetup."LCY Code");
//         SummaryObject.Add('TaxSummary', TaxObject);

//         InvoiceObject.Add('InvoiceHeader', InvoiceHeaderObj);
//         InvoiceObject.Add('InvoiceParty', PartyObject);
//         InvoiceObject.Add('InvoiceDetail', InvoiceDetailObject);
//         InvoiceObject.Add('InvoiceSummary', SummaryObject);
//         MainObject.Add('Invoice', InvoiceObject);
//         MainObject.WriteTo(JSONText);
//         exit(JSONText);
//     end;

//     procedure BuildCrMemoJSON(DocumentNo: Code[20]): Text
//     var
//         Errors: List of [Text];
//         Validator: Codeunit "I2I E-Invoice Validator";
//         BankAccount: Record "Bank Account";
//         BillToCustomer: Record Customer;
//         CompanyInformation: Record "Company Information";
//         Currency: Record Currency;
//         GLSetup: Record "General Ledger Setup";
//         Item: Record Item;
//         PaymentTerms: Record "Payment Terms";
//         SellToCustomer: Record Customer;
//         VATPostingSetup: Record "VAT Posting Setup";
//         SalesInvoiceHeader: Record "Sales Invoice Header";
//         SalesCrMemoHeader: Record "Sales Cr.Memo Header";
//         SalesCrMemoLine: Record "Sales Cr.Memo Line";
//         UnitofMeasure: Record "Unit of Measure";
//         VATAmountLine: Record "VAT Amount Line" temporary;
//         LinesArray: JsonArray;
//         SubArray: JsonArray;
//         AllowancesObject: JsonObject;
//         CrMemoDetailObject: JsonObject;
//         CrMemoHeaderObj: JsonObject;
//         CrMemoObject: JsonObject;
//         ItemObject: JsonObject;
//         MainObject: JsonObject;
//         PartyBuyerObject: JsonObject;
//         PartyObject: JsonObject;
//         PartySellerObject: JsonObject;
//         SubObject: JsonObject;
//         SummaryObject: JsonObject;
//         TaxObject: JsonObject;
//         InvoiceIssueDate: Text[100];
//         CurrencyISO: Code[10];
//         BuyerCountryISO: Code[10];
//         SellerCountryISO: Code[10];
//         BuyerTRN: Text;
//         BuyerRegisteredName: Text;
//         BuyerName: Text;
//         BuyerRegistrationNumber: Text;
//         BuyerAddress: Text;
//         BuyerAddress2: Text;
//         BuyerCity: Text;
//         BuyerPostCode: Text;
//         BuyerState: Text;
//         BuyerCountryRegionCode: Code[10];
//         BuyerContactName: Text;
//         BuyerPhone: Text;
//         BuyerEmail: Text;
//         JSONText: Text;
//     begin
//         if not Validator.ValidateCreditMemo(DocumentNo, Errors) then
//             Error(JSONValidationFailedErr, Validator.FormatValidationErrors(Errors));

//         SalesCrMemoHeader.Get(DocumentNo);
//         GLSetup.Get();
//         CompanyInformation.Get();
//         if SalesCrMemoHeader."Bill-to Customer No." <> '' then
//             BillToCustomer.Get(SalesCrMemoHeader."Bill-to Customer No.");
//         if SalesCrMemoHeader."Sell-to Customer No." <> '' then
//             SellToCustomer.Get(SalesCrMemoHeader."Sell-to Customer No.");
//         BuyerTRN := Validator.GetBuyerTRN(SalesCrMemoHeader."VAT Registration No.", SalesCrMemoHeader."Bill-to Customer No.");
//         BuyerRegisteredName := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Name", BillToCustomer.Name);
//         BuyerName := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Name 2", BillToCustomer."Name 2");
//         BuyerRegistrationNumber := Validator.GetBuyerValue(SalesCrMemoHeader."Registration Number", BillToCustomer."Registration Number");
//         BuyerAddress := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Address", BillToCustomer.Address);
//         BuyerAddress2 := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Address 2", BillToCustomer."Address 2");
//         BuyerCity := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to City", BillToCustomer.City);
//         BuyerPostCode := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Post Code", BillToCustomer."Post Code");
//         BuyerState := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to County", BillToCustomer.County);
//         BuyerCountryRegionCode := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Country/Region Code", BillToCustomer."Country/Region Code");
//         BuyerContactName := Validator.GetBuyerValue(SalesCrMemoHeader."Bill-to Contact", BillToCustomer.Contact);
//         BuyerPhone := Validator.GetBuyerValue(SalesCrMemoHeader."Sell-to Phone No.", SellToCustomer."Phone No.");
//         BuyerEmail := Validator.GetBuyerValue(SalesCrMemoHeader."Sell-to E-Mail", SellToCustomer."E-Mail");
//         InvoiceIssueDate := FormatInvoiceIssueDate(SalesCrMemoHeader."Posting Date", SalesCrMemoHeader.SystemCreatedAt);
//         BuyerCountryISO := GetCountryISOCode(SalesCrMemoHeader."No.", 'Buyer', BuyerCountryRegionCode);
//         if BuyerCountryISO <> 'AE' then
//             Error('Internal check failed: buyer country validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");

//         SalesCrMemoHeader.CalcFields("Amount Including VAT", Amount);
//         CrMemoHeaderObj.Add('InvoiceNumber', SalesCrMemoHeader."No.");
//         CrMemoHeaderObj.Add('GovernmentDocumentNumber', LowerCase(DelChr(Format(SalesCrMemoHeader.SystemId), '=', '{}')));
//         CrMemoHeaderObj.Add('TransactionType', '00000000');
//         CrMemoHeaderObj.Add('InvoicePurposeCoded', 'C');
//         CrMemoHeaderObj.Add('InvoiceIssueDate', InvoiceIssueDate);
//         if SalesCrMemoHeader."VAT Reporting Date" <> 0D then
//             CrMemoHeaderObj.Add('TaxPointDate', Format(SalesCrMemoHeader."VAT Reporting Date", 0, '<Year4>-<Month,2>-<Day,2>'));

//         if SalesCrMemoHeader."Currency Code" <> '' then begin
//             if not Currency.Get(SalesCrMemoHeader."Currency Code") then
//                 Error('Internal check failed: currency validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");
//             if Currency."ISO Code" = '' then
//                 Error('Internal check failed: currency validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");
//             CurrencyISO := Currency."ISO Code";
//             CrMemoHeaderObj.Add('InvoiceCurrencyCoded', CurrencyISO);
//             CrMemoHeaderObj.Add('TaxCurrencyCoded', GLSetup."LCY Code");
//             if SalesCrMemoHeader."Currency Factor" <> 0 then begin
//                 Clear(SubObject);
//                 SubObject.Add('CalculationRate', 1 / SalesCrMemoHeader."Currency Factor");
//                 CrMemoHeaderObj.Add('TaxExchangeRate', SubObject);
//             end else
//                 Error('Internal check failed: currency factor validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");
//         end else begin
//             CurrencyISO := GLSetup."LCY Code";
//             CrMemoHeaderObj.Add('InvoiceCurrencyCoded', CurrencyISO);
//         end;

//         if SalesCrMemoHeader."Applies-to Doc. No." = '' then
//             Error('Internal check failed: applies-to invoice validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");
//         if not SalesInvoiceHeader.Get(SalesCrMemoHeader."Applies-to Doc. No.") then
//             Error('Internal check failed: original invoice validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");
//         Clear(SubObject);
//         SubObject.Add('PrecedingInvoiceNumber', SalesInvoiceHeader."No.");
//         SubObject.Add('PrecedingInvoiceIssueDate', Format(SalesInvoiceHeader."Posting Date", 0, '<Year4>-<Month,2>-<Day,2>'));
//         CrMemoHeaderObj.Add('PrecedingInvoiceReference', SubObject);
//         if SalesCrMemoHeader."Your Reference" <> '' then
//             CrMemoHeaderObj.Add('InvIdInCustomerSys', SalesCrMemoHeader."Your Reference");

//         if (SalesCrMemoHeader."Payment Terms Code" <> '') and PaymentTerms.Get(SalesCrMemoHeader."Payment Terms Code") then
//             AddTextIfNotBlank(CrMemoHeaderObj, 'PaymentTermsNote', PaymentTerms.Description);

//         CrMemoHeaderObj.Add('CreditNoteReasonCode', 'DL8.61.1.E');

//         Clear(SubObject);
//         if SalesCrMemoHeader."Company Bank Account Code" <> '' then begin
//             if not BankAccount.Get(SalesCrMemoHeader."Company Bank Account Code") then
//                 Error('Internal check failed: bank account %1 on credit memo %2 does not exist.', SalesCrMemoHeader."Company Bank Account Code", SalesCrMemoHeader."No.");
//             AddTextIfNotBlank(SubObject, 'AccountID', BankAccount.IBAN);
//             AddTextIfNotBlank(SubObject, 'AccountName', BankAccount.Name);
//             AddTextIfNotBlank(SubObject, 'BranchID', BankAccount."SWIFT Code");
//         end else begin
//             AddTextIfNotBlank(SubObject, 'AccountID', CompanyInformation.IBAN);
//             AddTextIfNotBlank(SubObject, 'AccountName', CompanyInformation.Name);
//             AddTextIfNotBlank(SubObject, 'BranchID', CompanyInformation."SWIFT Code");
//         end;
//         if SubObject.Keys().Count() > 0 then
//             CrMemoHeaderObj.Add('PayeeFinancialAccount', SubObject);
//         Clear(SubObject);

//         PartySellerObject.Add('TaxID', GetCleanTRN(SalesCrMemoHeader."No.", 'Seller', CompanyInformation."VAT Registration No."));
//         SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesCrMemoHeader."No.", 'Seller', CompanyInformation."VAT Registration No."), 1, 10));
//         SubObject.Add('SchemeID', '0235');
//         PartySellerObject.Add('UBLEndpoint', SubObject);
//         AddTextIfNotBlank(PartySellerObject, 'RegisteredName', CompanyInformation.Name);
//         AddTextIfNotBlank(PartySellerObject, 'Name', CompanyInformation."Name 2");
//         AddTextIfNotBlank(PartySellerObject, 'NationalIdentificationNr', CompanyInformation."Registration No.");
//         AddTextIfNotBlank(PartySellerObject, 'Street', CompanyInformation.Address + ' ' + CompanyInformation."Address 2");
//         AddTextIfNotBlank(PartySellerObject, 'City', CompanyInformation.City);
//         AddTextIfNotBlank(PartySellerObject, 'PostalCode', CompanyInformation."Post Code");
//         AddTextIfNotBlank(PartySellerObject, 'State', NormalizeEmirateCode(CompanyInformation.County));
//         SellerCountryISO := GetCountryISOCode(SalesCrMemoHeader."No.", 'Seller', CompanyInformation."Country/Region Code");
//         if SellerCountryISO <> 'AE' then
//             Error('Internal check failed: seller country validation was bypassed for credit memo %1.', SalesCrMemoHeader."No.");
//         PartySellerObject.Add('Country', SellerCountryISO);
//         CheckEmirate(SalesCrMemoHeader."No.", 'Seller', SellerCountryISO, CompanyInformation.County);
//         AddTextIfNotBlank(PartySellerObject, 'ContactName', CompanyInformation.Name);
//         AddTextIfNotBlank(PartySellerObject, 'ContactNumber', CompanyInformation."Phone No.");
//         AddTextIfNotBlank(PartySellerObject, 'ContactEmail', CompanyInformation."E-Mail");
//         PartyObject.Add('SellerParty', PartySellerObject);

//         Clear(SubObject);
//         PartyBuyerObject.Add('TaxID', GetCleanTRN(SalesCrMemoHeader."No.", 'Buyer', BuyerTRN));
//         SubObject.Add('EndpointID', CopyStr(GetCleanTRN(SalesCrMemoHeader."No.", 'Buyer', BuyerTRN), 1, 10));
//         SubObject.Add('SchemeID', '0235');
//         PartyBuyerObject.Add('UBLEndpoint', SubObject);
//         AddTextIfNotBlank(PartyBuyerObject, 'RegisteredName', BuyerRegisteredName);
//         AddTextIfNotBlank(PartyBuyerObject, 'Name', BuyerName);
//         AddTextIfNotBlank(PartyBuyerObject, 'NationalIdentificationNr', BuyerRegistrationNumber);
//         AddTextIfNotBlank(PartyBuyerObject, 'Street', BuyerAddress + ' ' + BuyerAddress2);
//         AddTextIfNotBlank(PartyBuyerObject, 'City', BuyerCity);
//         AddTextIfNotBlank(PartyBuyerObject, 'PostalCode', BuyerPostCode);
//         AddTextIfNotBlank(PartyBuyerObject, 'State', NormalizeEmirateCode(BuyerState));
//         PartyBuyerObject.Add('Country', BuyerCountryISO);
//         CheckEmirate(SalesCrMemoHeader."No.", 'Buyer', BuyerCountryISO, BuyerState);
//         AddTextIfNotBlank(PartyBuyerObject, 'ContactName', BuyerContactName);
//         AddTextIfNotBlank(PartyBuyerObject, 'ContactNumber', BuyerPhone);
//         AddTextIfNotBlank(PartyBuyerObject, 'ContactEmail', BuyerEmail);
//         PartyObject.Add('BuyerParty', PartyBuyerObject);

//         SalesCrMemoLine.SetRange("Document No.", SalesCrMemoHeader."No.");
//         SalesCrMemoLine.SetFilter(Type, '<>%1', SalesCrMemoLine.Type::" ");
//         SalesCrMemoLine.SetFilter(Quantity, '<>0');
//         if SalesCrMemoLine.FindSet() then begin
//             repeat
//                 Clear(ItemObject);
//                 Clear(SubArray);
//                 Clear(SubObject);
//                 Clear(AllowancesObject);
//                 Clear(Item);
//                 ItemObject.Add('ItemNum', SalesCrMemoLine."Line No." div 10000);
//                 ItemObject.Add('Name', SalesCrMemoLine.Description);
//                 ItemObject.Add('QuantityValue', SalesCrMemoLine.Quantity);
//                 if (SalesCrMemoLine.Type = SalesCrMemoLine.Type::"G/L Account") and (SalesCrMemoLine."Unit of Measure Code" = '') then
//                     ItemObject.Add('UnitOfMeasure', 'C62')
//                 else begin
//                     if not UnitofMeasure.Get(SalesCrMemoLine."Unit of Measure Code") or (UnitofMeasure."International Standard Code" = '') then
//                         Error('Internal check failed: unit of measure validation was bypassed for credit memo %1 line %2.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.");
//                     ItemObject.Add('UnitOfMeasure', UnitofMeasure."International Standard Code");
//                 end;
//                 ItemObject.Add('UnitPriceValue', SalesCrMemoLine."Unit Price" - SalesCrMemoLine."Line Discount Amount" / SalesCrMemoLine.Quantity);
//                 ItemObject.Add('MonetaryUnitOfMeasureBase', 1);
//                 ItemObject.Add('MonetaryNetValue', SalesCrMemoLine."Line Amount");
//                 ItemObject.Add('MonetaryGrossValue', SalesCrMemoLine."Amount Including VAT");
//                 ItemObject.Add('TaxAmount', SalesCrMemoLine."Amount Including VAT" - SalesCrMemoLine."Line Amount");
//                 if not VATPostingSetup.Get(SalesCrMemoLine."VAT Bus. Posting Group", SalesCrMemoLine."VAT Prod. Posting Group") then
//                     Error('Internal check failed: VAT Posting Setup validation was bypassed for credit memo %1 line %2.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.");
//                 ItemObject.Add('TaxCategoryCoded', VATPostingSetup."Tax Category");
//                 ItemObject.Add('TaxPercent', SalesCrMemoLine."VAT %");
//                 if SalesCrMemoLine."VAT %" = 0 then
//                     AddTextIfNotBlank(ItemObject, 'LineExemptionReasonCode', VATPostingSetup."VAT Clause Code");
//                 if SalesCrMemoLine.Type = SalesCrMemoLine.Type::Item then begin
//                     ItemObject.Add('ItemCategory', 'G');
//                     ItemObject.Add('SellerItemID', SalesCrMemoLine."No.");
//                     if not Item.Get(SalesCrMemoLine."No.") or (DelChr(Item."Tariff No.", '=', '.') = '') then
//                         Error('Internal check failed: item tariff validation was bypassed for credit memo %1 line %2.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.");
//                     AddTextIfNotBlank(ItemObject, 'HarmonisedSystemID', DelChr(Item."Tariff No.", '=', '.'));
//                 end else
//                     if SalesCrMemoLine.Type = SalesCrMemoLine.Type::"G/L Account" then
//                         ItemObject.Add('ItemCategory', 'S')
//                     else
//                         Error('Internal check failed: supported line validation was bypassed for credit memo %1 line %2.', SalesCrMemoHeader."No.", SalesCrMemoLine."Line No.");
//                 SubObject.Add('ModificationTypeCode', false);
//                 SubObject.Add('MonetaryNetAmountChange', SalesCrMemoLine."Line Discount Amount" / SalesCrMemoLine.Quantity);
//                 SubObject.Add('MonetaryNetBaseAmount', SalesCrMemoLine."Unit Price");
//                 SubArray.Add(SubObject);
//                 AllowancesObject.Add('Item', SubArray);
//                 ItemObject.Add('AllowancesAndCharges', AllowancesObject);
//                 LinesArray.Add(ItemObject);
//             until SalesCrMemoLine.Next() = 0;
//         end;
//         CrMemoDetailObject.Add('Item', LinesArray);
//         SummaryObject.Add('LinesNetValue', SalesCrMemoHeader.Amount);
//         SummaryObject.Add('NetValue', SalesCrMemoHeader.Amount);
//         SummaryObject.Add('TaxValue', SalesCrMemoHeader."Amount Including VAT" - SalesCrMemoHeader.Amount);
//         SummaryObject.Add('GrossValue', SalesCrMemoHeader."Amount Including VAT");
//         SummaryObject.Add('AmountPayable', SalesCrMemoHeader."Amount Including VAT");
//         SummaryObject.Add('TaxIndicator', SalesCrMemoHeader."Prices Including VAT");
//         SalesCrMemoLine.CalcVATAmountLines(SalesCrMemoHeader, VATAmountLine);
//         TaxObject := BuildTaxSummary(VATAmountLine, CurrencyISO, GLSetup."LCY Code");
//         SummaryObject.Add('TaxSummary', TaxObject);

//         CrMemoObject.Add('InvoiceHeader', CrMemoHeaderObj);
//         CrMemoObject.Add('InvoiceParty', PartyObject);
//         CrMemoObject.Add('InvoiceDetail', CrMemoDetailObject);
//         CrMemoObject.Add('InvoiceSummary', SummaryObject);
//         MainObject.Add('Invoice', CrMemoObject);
//         MainObject.WriteTo(JSONText);
//         exit(JSONText);
//     end;

//     local procedure BuildTaxSummary(var VATAmountLine: Record "VAT Amount Line" temporary; CurrencyCode: Code[10]; LCYCode: Code[10]): JsonObject
//     var
//         VATClause: Record "VAT Clause";
//         VATPostingSetup: Record "VAT Posting Setup";
//         TaxArray: JsonArray;
//         TaxLineObject: JsonObject;
//         TaxObject: JsonObject;
//     begin
//         if CurrencyCode = '' then
//             CurrencyCode := LCYCode;
//         if VATAmountLine.FindSet() then
//             repeat
//                 Clear(TaxLineObject);
//                 TaxLineObject.Add('TaxableAmount', VATAmountLine."VAT Base");
//                 TaxLineObject.Add('TaxAmount', VATAmountLine."VAT Amount");
//                 VATPostingSetup.SetRange("VAT Identifier", VATAmountLine."VAT Identifier");
//                 if not VATPostingSetup.FindFirst() then
//                     Error('VAT Amount Line has no matching VAT Posting Setup.');
//                 TaxLineObject.Add('TaxCategoryCoded', VATPostingSetup."Tax Category");
//                 TaxLineObject.Add('TaxPercent', VATAmountLine."VAT %");
//                 TaxLineObject.Add('TaxCurrencyCoded', CurrencyCode);
//                 if VATPostingSetup."Tax Category" = 'Z' then begin
//                     if (VATAmountLine."VAT Clause Code" = '') or not VATClause.Get(VATAmountLine."VAT Clause Code") or (DelChr(VATClause.Description, '<>', ' ') = '') then
//                         Error('Internal check failed: zero-rated VAT clause validation was bypassed.');
//                     TaxLineObject.Add('TaxExemptionReasonCode', VATClause.Code);
//                     TaxLineObject.Add('TaxExemptionReason', VATClause.Description);
//                 end else
//                     if VATClause.Get(VATAmountLine."VAT Clause Code") then begin
//                         TaxLineObject.Add('TaxExemptionReasonCode', VATClause.Code);
//                         TaxLineObject.Add('TaxExemptionReason', VATClause.Description);
//                     end;
//                 TaxArray.Add(TaxLineObject);
//             until VATAmountLine.Next() = 0;
//         TaxObject.Add('Tax', TaxArray);
//         exit(TaxObject);
//     end;

//     local procedure GetCleanTRN(DocumentNo: Code[20]; PartyName: Text; RawTRN: Text): Text
//     var
//         TRN: Text;
//         Position: Integer;
//         Character: Text[1];
//     begin
//         TRN := DelChr(RawTRN, '=', ' -');
//         if StrLen(TRN) <> 15 then
//             Error('Internal check failed: %1 TRN validation was bypassed for document %2.', PartyName, DocumentNo);
//         for Position := 1 to StrLen(TRN) do begin
//             Character := CopyStr(TRN, Position, 1);
//             if StrPos('0123456789', Character) = 0 then
//                 Error('Internal check failed: %1 TRN validation was bypassed for document %2.', PartyName, DocumentNo);
//         end;
//         exit(TRN);
//     end;

//     local procedure GetCountryISOCode(DocumentNo: Code[20]; PartyName: Text; CountryCode: Code[10]): Code[10]
//     var
//         Country: Record "Country/Region";
//     begin
//         if (CountryCode <> '') and Country.Get(CountryCode) and (Country."ISO Code" <> '') then
//             exit(Country."ISO Code");
//         Error('Internal check failed: country/region validation was bypassed for %1 %2.', PartyName, DocumentNo);
//     end;

//     local procedure CheckEmirate(DocumentNo: Code[20]; PartyName: Text; CountryISO: Code[10]; State: Text)
//     var
//         NormalizedState: Text;
//     begin
//         if CountryISO <> 'AE' then
//             exit;
//         NormalizedState := NormalizeEmirateCode(State);
//         if not (NormalizedState in ['AUH', 'DXB', 'SHJ', 'AJM', 'UAQ', 'RAK', 'FUJ']) then
//             Error('Internal check failed: emirate validation was bypassed for %1 %2.', PartyName, DocumentNo);
//     end;

//     local procedure NormalizeEmirateCode(State: Text): Text
//     begin
//         exit(UpperCase(DelChr(State, '<>', ' ')));
//     end;

//     local procedure FormatInvoiceIssueDate(PostingDate: Date; CreatedAt: DateTime): Text[100]
//     var
//         UTCOffset: Duration;
//         UAETime: Text[8];
//     begin
//         UTCOffset := 4 * 60 * 60 * 1000;
//         UAETime := CopyStr(Format(CreatedAt + UTCOffset, 0, 9), 12, 8);
//         exit(Format(PostingDate, 0, '<Year4>-<Month,2>-<Day,2>') + 'T' + UAETime);
//     end;

//     local procedure AddTextIfNotBlank(var Target: JsonObject; PropertyName: Text; Value: Text)
//     begin
//         Value := DelChr(Value, '<>', ' ');
//         if Value <> '' then
//             Target.Add(PropertyName, Value);
//     end;

//     var
//         JSONValidationFailedErr: Label 'E-invoice JSON cannot be generated because validation failed:\%1', Comment = '%1 = document validation errors';
// }