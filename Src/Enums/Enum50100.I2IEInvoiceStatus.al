enum 50100 "I2I E-Invoice Status"
{
    Extensible = true;

    value(0; " ") { Caption = ' '; }
    value(1; Open) { Caption = 'Open'; }
    value(2; "In Progress") { Caption = 'In Progress'; }
    value(3; Processed) { Caption = 'Processed'; }
    value(4; Failed) { Caption = 'Failed'; }
    value(5; Error) { Caption = 'Error'; }
}