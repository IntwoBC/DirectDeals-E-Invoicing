tableextension 50100 "I2I Sales Invoice Header" extends "Sales Invoice Header"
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
    }
}
