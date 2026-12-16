table 50103 "I2I E-Inv. Preview Line"
{
    // In memory only (TableType = Temporary). Holds both the sales lines (Kind = Line)
    // and the tax summary rows (Kind = Tax) of one preview.
    Caption = 'E-Invoice Preview Line';
    TableType = Temporary;
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Kind"; Option)
        {
            Caption = 'Kind';
            OptionMembers = Line,Tax;
            OptionCaption = 'Line,Tax';
        }
        field(2; "Line No."; Integer) { Caption = 'Line'; }
        field(3; "BC Line No."; Integer) { Caption = 'BC Line No.'; }
        field(4; "Item Num"; Text[20]) { Caption = 'Item Num'; }
        field(5; "Seller Item ID"; Text[50]) { Caption = 'No.'; }
        field(6; "Name"; Text[250]) { Caption = 'Name'; }
        field(7; "Item Category"; Text[10]) { Caption = 'Category'; }
        field(8; "HS Code"; Text[20]) { Caption = 'HS Code'; }
        field(9; "Quantity"; Text[30]) { Caption = 'Quantity'; }
        field(10; "Unit of Measure"; Text[10]) { Caption = 'Unit'; }
        field(11; "Unit Price"; Text[30]) { Caption = 'Unit Price'; }
        field(12; "Discount per Unit"; Text[30]) { Caption = 'Discount per Unit'; }
        field(13; "Net Value"; Text[30]) { Caption = 'Net'; }
        field(14; "Tax Category"; Text[10]) { Caption = 'Tax Category'; }
        field(15; "Tax Percent"; Text[10]) { Caption = 'Tax %'; }
        field(16; "Taxable Amount"; Text[30]) { Caption = 'Taxable Amount'; }
        field(17; "Tax Amount"; Text[30]) { Caption = 'Tax'; }
        field(18; "Gross Value"; Text[30]) { Caption = 'Gross'; }
        field(19; "Tax Currency"; Text[10]) { Caption = 'Currency'; }
        field(20; "Exemption Code"; Text[50]) { Caption = 'Exemption Code'; }
        field(21; "Exemption Reason"; Text[250]) { Caption = 'Exemption Reason'; }
        field(22; "Errors"; Text[2048]) { Caption = 'Errors'; }
        field(23; "Has Errors"; Boolean) { Caption = 'Has Errors'; }
    }

    keys
    {
        key(PK; "Kind", "Line No.") { Clustered = true; }
    }
}
