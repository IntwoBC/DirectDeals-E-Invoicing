tableextension 50101 "I2I Sales Cr.Memo Header" extends "Sales Cr.Memo Header"
{
    fields
    {
        field(50200; "I2I E-Invoice Status"; Enum "I2I E-Invoice Status")
        {
            Caption = 'E-Invoice Status';
            DataClassification = ToBeClassified;
        }
        // set at posting when the posted No. Series is the one in E-Invoice Setup
        field(50201; "I2I Send to FTA"; Boolean)
        {
            Caption = 'Send to FTA';
            DataClassification = CustomerContent;
        }
        // original invoice for e-invoicing when Applies-to Doc. No. is blank
        field(50202; "I2I Invoice Reference"; Code[20])
        {
            Caption = 'Invoice Reference';
            DataClassification = CustomerContent;
            // TableRelation = "Sales Invoice Header"."No.";
        }
    }
}

