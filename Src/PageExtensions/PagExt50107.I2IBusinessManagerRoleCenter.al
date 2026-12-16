pageextension 50107 "I2I Business Manager RC" extends "Business Manager Role Center"
{
    layout
    {
        addfirst(rolecenter)
        {
            part(I2IEInvoiceActivities; "I2I E-Invoice Activities")
            {
                ApplicationArea = All;
            }
            // part(I2IEInvoiceStatusChart; "I2I E-Invoice Status Chart")
            // {
            //     ApplicationArea = All;
            // }
        }
    }
    actions
    {
        addafter(Action41)
        {
            group(I2IEInvoice)
            {
                Caption = 'E-Invoice';
                Image = Home;

                action(I2IEInvoiceSetup)
                {
                    ApplicationArea = All;
                    Caption = 'E-Invoice Setup';
                    Image = Setup;
                    RunObject = Page "I2I E-Invoice Setup";
                    ToolTip = 'Configure E-Invoice processing and submission settings.';
                }
                action(I2IEInvoiceLogEntries)
                {
                    ApplicationArea = All;
                    Caption = 'Log Entries';
                    Image = Log;
                    RunObject = Page "I2I E-Invoice Log Entires";
                    ToolTip = 'View E-Invoice submission and processing log entries.';
                }
                action(I2IEInvoiceJobQueueEntries)
                {
                    ApplicationArea = All;
                    Caption = 'Job Queue Entries';
                    Image = JobListSetup;
                    RunObject = Page "Job Queue Entries";
                    // 50107 = codeunit "I2I E-Invoice Job Queue Runner" (SEND and REPORT jobs)
                    RunPageView = where("Object Type to Run" = const(Codeunit), "Object ID to Run" = const(50107));
                    ToolTip = 'View the job queue entries that send e-invoices and retrieve the Infinite reports.';
                }
            }
        }
    }
}
