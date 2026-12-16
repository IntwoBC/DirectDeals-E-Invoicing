codeunit 50107 "I2I E-Invoice Job Queue Runner"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD;

    TableNo = "Job Queue Entry";


    trigger OnRun()
    var
        Sender: Codeunit "I2I E-Invoice Sender";
        ReportJob: Codeunit "I2I E-Invoice Report Job";
    begin
        case Rec."Parameter String" of
            'SEND':
                Sender.Run();

            'REPORT':
                ReportJob.Run();
            else
                Error('Invalid E-Invoice Job Queue parameter: %1', Rec."Parameter String");
        end;
    end;
}
