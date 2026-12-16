codeunit 50108 "I2I E-Invoice Job Queue Create"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD, tabledata "Job Queue Entry" = RIM;

    procedure CreateJobQueueEntries()
    begin
        CreateJobQueueEntry('SEND', 'I2I Send E-Invoices');
        CreateJobQueueEntry('REPORT', 'I2I Retrieve E-Invoice Reports');
    end;

    local procedure CreateJobQueueEntry(ParameterValue: Text[250]; JobDescription: Text[250])
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"I2I E-Invoice Job Queue Runner");
        JobQueueEntry.SetRange("Parameter String", ParameterValue);
        if JobQueueEntry.FindFirst() then
            exit;

        Clear(JobQueueEntry);
        JobQueueEntry.InitRecurringJob(1);
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Codeunit;
        JobQueueEntry."Object ID to Run" := Codeunit::"I2I E-Invoice Job Queue Runner";
        JobQueueEntry."Parameter String" := ParameterValue;
        JobQueueEntry.Description := JobDescription;
        JobQueueEntry."Earliest Start Date/Time" := CurrentDateTime();
        JobQueueEntry."Maximum No. of Attempts to Run" := 3;
        Codeunit.Run(Codeunit::"Job Queue - Enqueue", JobQueueEntry);
    end;
}
