table 50102 "I2I E-Inv. Preview Header"
{
    // In memory only (TableType = Temporary): no database table, no schema, nothing to upgrade.
    // One record per preview, filled by codeunit "I2I E-Inv. Preview Mgt." from the JSON.
    Caption = 'E-Invoice Preview Header';
    TableType = Temporary;
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer) { Caption = 'Entry No.'; }
        field(2; "Document Type"; Enum "Sales Document Type") { Caption = 'Document Type'; }
        field(3; "Document No."; Code[20]) { Caption = 'Document No.'; }
        field(4; "Source Info"; Text[250]) { Caption = 'Source'; }
        field(5; "E-Invoice Status"; Enum "I2I E-Invoice Status") { Caption = 'E-Invoice Status'; }
        field(6; "Has JSON"; Boolean) { Caption = 'Has JSON'; }
        field(7; "Has Errors"; Boolean) { Caption = 'Has Errors'; }
        field(8; "Validation Errors"; Text[2048]) { Caption = 'Validation Errors (now)'; }
        field(9; "Infinite Message"; Text[2048]) { Caption = 'Last Infinite Rejection'; }
        field(10; "JSON Payload"; Blob) { Caption = 'JSON Payload'; }

        // Invoice details
        field(20; "Invoice Number"; Text[50]) { Caption = 'Invoice Number'; }
        field(21; "Government Document No."; Text[50]) { Caption = 'Government Document No. (UUID)'; }
        field(22; "Transaction Type"; Text[20]) { Caption = 'Transaction Type'; }
        field(23; "Invoice Purpose"; Text[10]) { Caption = 'Invoice Purpose'; }
        field(24; "Issue Date"; Text[30]) { Caption = 'Issue Date'; }
        field(25; "Due Date"; Text[30]) { Caption = 'Due Date'; }
        field(27; "Currency"; Text[10]) { Caption = 'Currency'; }
        field(28; "Tax Currency"; Text[10]) { Caption = 'Tax Currency'; }
        field(29; "Exchange Rate"; Text[30]) { Caption = 'Exchange Rate'; }
        field(30; "Customer Reference"; Text[100]) { Caption = 'Customer Reference'; }
        field(31; "Preceding Invoice No."; Text[50]) { Caption = 'Preceding Invoice No.'; }
        field(32; "Preceding Invoice Date"; Text[30]) { Caption = 'Preceding Invoice Date'; }
        field(33; "Credit Note Reason"; Text[50]) { Caption = 'Credit Note Reason Code'; }

        // Payment details
        field(40; "Payment Means Code"; Text[10]) { Caption = 'Payment Means Code'; }
        field(41; "Payment Method"; Text[100]) { Caption = 'Payment Method'; }
        field(42; "Payment Terms"; Text[250]) { Caption = 'Payment Terms'; }
        field(43; "IBAN"; Text[50]) { Caption = 'IBAN'; }
        field(44; "Account Name"; Text[100]) { Caption = 'Account Name'; }
        field(45; "SWIFT"; Text[20]) { Caption = 'SWIFT'; }

        // Seller party
        field(50; "Seller TRN"; Text[20]) { Caption = 'TRN'; }
        field(51; "Seller Endpoint"; Text[30]) { Caption = 'Peppol Endpoint'; }
        field(52; "Seller Registered Name"; Text[100]) { Caption = 'Registered Name'; }
        field(53; "Seller Name"; Text[100]) { Caption = 'Name'; }
        field(54; "Seller Street"; Text[250]) { Caption = 'Street'; }
        field(55; "Seller City"; Text[50]) { Caption = 'City'; }
        field(56; "Seller Postal Code"; Text[20]) { Caption = 'Postal Code'; }
        field(57; "Seller Emirate"; Text[10]) { Caption = 'Emirate'; }
        field(58; "Seller Country"; Text[10]) { Caption = 'Country'; }
        field(59; "Seller Registration No."; Text[50]) { Caption = 'Registration No.'; }
        field(60; "Seller Contact"; Text[250]) { Caption = 'Contact'; }

        // Buyer party
        field(70; "Buyer TRN"; Text[20]) { Caption = 'TRN'; }
        field(71; "Buyer Endpoint"; Text[30]) { Caption = 'Peppol Endpoint'; }
        field(72; "Buyer Registered Name"; Text[100]) { Caption = 'Registered Name'; }
        field(73; "Buyer Name"; Text[100]) { Caption = 'Name'; }
        field(74; "Buyer Street"; Text[250]) { Caption = 'Street'; }
        field(75; "Buyer City"; Text[50]) { Caption = 'City'; }
        field(76; "Buyer Postal Code"; Text[20]) { Caption = 'Postal Code'; }
        field(77; "Buyer Emirate"; Text[10]) { Caption = 'Emirate'; }
        field(78; "Buyer Country"; Text[10]) { Caption = 'Country'; }
        field(79; "Buyer Registration No."; Text[50]) { Caption = 'Registration No.'; }
        field(80; "Buyer Contact"; Text[250]) { Caption = 'Contact'; }

        // Totals
        field(90; "Lines Net Value"; Text[30]) { Caption = 'Lines Net Value'; }
        field(91; "Net Value"; Text[30]) { Caption = 'Net Value'; }
        field(92; "Tax Value"; Text[30]) { Caption = 'Tax Value'; }
        field(93; "Gross Value"; Text[30]) { Caption = 'Gross Value'; }
        field(94; "Amount Payable"; Text[30]) { Caption = 'Amount Payable'; }
        field(95; "Prices Incl. VAT"; Text[10]) { Caption = 'Prices Incl. VAT'; }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }
}
