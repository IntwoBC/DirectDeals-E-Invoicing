enum 50102 "I2I E-Invoice Event Type"
{
    Extensible = true;

    value(0; Created) { }
    value(1; "Request Sent") { }
    value(2; Receipt)
    {
        Caption = 'Receipt (202)';
    }
    value(3; Duplicate)
    {
        Caption = 'Duplicate (302)';
    }
    value(4; "Report Received") { }
    value(5; "Report Acknowledged") { }
    value(6; "Technical Error") { }
    value(7; "Validation Failed") { }
    value(8; Reset) { }
    value(9; "Report Unmatched") { }
    value(10; Rejected) { }
    value(11; Preview)
    {
        Caption = 'Preview';
    }
}
