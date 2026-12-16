table 50101 "I2I E-Invoice Log Entry"
{
    Caption = 'E-Invoice Log Entry';
    DataClassification = ToBeClassified;

    fields
    {
        field(1; "I2I Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "I2I Document Type"; Enum "Sales Document Type")
        {
            Caption = 'Document Type';
        }
        field(3; "I2I Document No."; Code[20])
        {
            Caption = 'Document No.';
        }
        field(4; "I2I Event Type"; Enum "I2I E-Invoice Event Type")
        {
            Caption = 'Event Type';
        }
        field(5; "I2I Entry Date Time"; DateTime)
        {
            Caption = 'Entry Date Time';
        }
        field(6; "I2I Status"; Enum "I2I E-Invoice Status")
        {
            Caption = 'Status';
        }
        field(7; "I2I Client Transmission ID"; Text[100])
        {
            Caption = 'Client Transmission ID';
        }
        field(8; "I2I Transmission ID"; Text[100])
        {
            Caption = 'Transmission ID';
        }
        field(9; "I2I Event ID"; Text[50])
        {
            Caption = 'Event ID';
        }
        field(10; "I2I HTTP Status Code"; Integer)
        {
            Caption = 'HTTP Status Code';
        }
        field(11; "I2I Message"; Text[2048])
        {
            Caption = 'Message';
        }
        field(12; "I2I Request Payload"; Blob)
        {
            Caption = 'Request Payload';
            DataClassification = CustomerContent;
        }
        field(13; "I2I Response Payload"; Blob)
        {
            Caption = 'Response Payload';
            DataClassification = CustomerContent;
        }
        field(14; "I2I UserID"; Code[50])
        {
            Caption = 'UserID';
        }
        field(15; "I2I Attempt Count"; Integer)
        {
            Caption = 'Attempt Count';
        }
        field(16; "I2I Report Payload"; Blob)
        {
            Caption = 'Report Payload';
            DataClassification = CustomerContent;
        }
    }
    keys
    {
        key(PK; "I2I Entry No.")
        {
            Clustered = true;
        }
        key(Document; "I2I Document Type", "I2I Document No.") { }
        key(ClientTransmission; "I2I Client Transmission ID") { }
        key(Transmission; "I2I Transmission ID") { }
    }
    trigger OnInsert()
    begin
        if "I2I Entry Date Time" = 0DT then
            "I2I Entry Date Time" := CurrentDateTime();
        if "I2I UserID" = '' then
            "I2I UserID" := CopyStr(UserId(), 1, MaxStrLen("I2I UserID"));
    end;
}
