page 50100 "I2I E-Invoice Setup"
{
    ApplicationArea = All;
    Caption = 'E-Invoice Setup';
    PageType = Card;
    SourceTable = "I2I E-Invoice Setup";
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                Editable = IsEditMode;
                field("I2I Environment"; Rec."I2I Environment")
                {
                    ToolTip = 'Specifies which Infinite environment to use. Each environment has its own credentials. In PROD the testing period is switched off.';

                    trigger OnValidate()
                    begin
                        UpdateTestEnvironment();
                    end;
                }
                field("I2I Go-Live Date"; Rec."I2I Go-Live Date") { ToolTip = 'Specifies the first posting date that is e-invoiced. Documents posted before this date are not validated at posting and never sent. While it is blank, nothing is e-invoiced.'; }
                field("I2I Test Start Date"; Rec."I2I Test Start Date") { Enabled = IsTestEnvironment; ToolTip = 'Specifies the start of the testing period. Documents posted from this date until the Go-Live Date are e-invoiced too, by posting and by the job queue. Only outside PROD; it is cleared when the environment changes to PROD. Clear it to end testing.'; }
            }
            group(Connection)
            {
                Caption = 'Connection';
                Editable = IsEditMode;
                field("I2I Base URL"; Rec."I2I Base URL") { ToolTip = 'Specifies the server address without a trailing slash, for example https://api-edi-uat.cfdev1.i6e.cloud.'; }
                field("I2I Client ID"; Rec."I2I Client ID") { ToolTip = 'Specifies the client ID from Infinite.'; }
                field(ClientSecret; I2IClientSecretText)
                {
                    ApplicationArea = All;
                    Caption = 'Client Secret';
                    ExtendedDatatype = Masked;
                    ToolTip = 'Type a new secret to replace the stored one. Clear the field to remove it.';

                    trigger OnValidate()
                    begin
                        if I2IClientSecretText <> '********' then
                            Rec.SetClientSecret(I2IClientSecretText);
                        if Rec.HasClientSecret() then
                            I2IClientSecretText := '********'
                        else
                            I2IClientSecretText := '';
                    end;
                }
                field("I2I Token Path"; Rec."I2I Token Path")
                {
                    ToolTip = 'Specifies the path of the token endpoint.';
                }
                field("I2I Token Expires At"; Rec."I2I Token Expires At")
                {
                    Editable = false;
                    ToolTip = 'Specifies when the stored access token expires.';
                }
            }
            group(Endpoints)
            {
                Caption = 'API Endpoints';
                Editable = IsEditMode;
                field("I2I Submit Path"; Rec."I2I Submit Path")
                {
                    ToolTip = 'Specifies the path for submitting documents.';
                }
                field("I2I Report Poll Path"; Rec."I2I Report Poll Path")
                {
                    ToolTip = 'Specifies the path for reading the next report.';
                }
                field("I2I Acknowledge Path"; Rec."I2I Acknowledge Path")
                {
                    ToolTip = 'Specifies the path for acknowledging a report. The Event ID is added at the end.';
                }
                field("I2I Queue Metadata Path"; Rec."I2I Queue Metadata Path")
                {
                    ToolTip = 'Specifies the path for retrieving the next queue item metadata.';
                }
                field("I2I Document Content Path"; Rec."I2I Document Content Path")
                {
                    ToolTip = 'Specifies the path for retrieving document content. %1 is replaced with the document ID.';
                }
            }
            group(Headers)
            {
                Caption = 'Headers';
                Editable = IsEditMode;
                field("I2I API Version"; Rec."I2I API Version")
                {
                    ToolTip = 'Specifies the X-EDI-Version header.';
                }
                field("I2I Submit Document Type"; Rec."I2I Submit Document Type")
                {
                    ToolTip = 'Specifies the X-EDI-DocumentType for invoices and credit notes.';
                }
                field("I2I Report Document Type"; Rec."I2I Report Document Type")
                {
                    ToolTip = 'Specifies the X-EDI-DocumentType for the report queue.';
                }
                field("I2I Transmission Channel ID"; Rec."I2I Transmission Channel ID")
                {
                    ToolTip = 'Optional X-EDI-ClientTransmissionChannelId header. Use when multiple systems share the same credentials.';
                }
            }
            group(Processing)
            {
                Caption = 'Processing';
                Editable = IsEditMode;
                field("I2I Request Timeout (sec.)"; Rec."I2I Request Timeout (sec.)")
                {
                    ToolTip = 'Specifies how long to wait for Infinite before treating a call as a technical failure.';
                }
                field("I2I Max Technical Retries"; Rec."I2I Max Technical Retries")
                {
                    ToolTip = 'Specifies how many automatic retries follow a technical failure.';
                }
                field("I2I Max Documents per Run"; Rec."I2I Max Documents per Run")
                {
                    ToolTip = 'Specifies how many documents the send job handles per run.';
                }
                field("I2I Max Reports per Run"; Rec."I2I Max Reports per Run")
                {
                    ToolTip = 'Specifies how many reports the report job reads per run.';
                }
            }
            group(MasterData)
            {
                Caption = 'Default Master Data';
                Editable = IsEditMode;
                field("I2I Def. Credit Reason Code"; Rec."I2I Def. Credit Reason Code")
                {
                    ToolTip = 'Specifies the FTA reason code sent on credit notes.';
                }
                field("I2I Sales Product G/L"; Rec."I2I Sales Product G/L")
                {
                    ToolTip = 'Specifies the G/L account for product sales. A sales line with this G/L account is sent as goods when its Description 2 holds an item number that exists; the unit of measure and HS code are then taken from that item. Otherwise it is sent as a service.';
                }
                field("I2I VAT Clause for AE(VAT 0)"; Rec."I2I VAT Clause for AE(VAT 0)")
                {
                    ToolTip = 'Specifies the value of the VAT Clause for AE(VAT 0) field.', Comment = '%';
                }
                field("I2I VAT Clause Export(VAT 0)"; Rec."I2I VAT Clause Export(VAT 0)")
                {
                    ToolTip = 'Specifies the value of the VAT Clause for Export(VAT 0) field.', Comment = '%';
                }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action("I2I Edit Settings")
            {
                ApplicationArea = All;
                Caption = 'Edit Settings';
                ToolTip = 'Unlock the fields so you can change the connection, endpoints and processing settings.';
                Image = Edit;
                Visible = not IsEditMode;

                trigger OnAction()
                var
                    SetupPage: Page "I2I E-Invoice Setup";
                begin
                    if not Confirm(EditSettingsQst, false, Rec."I2I Environment") then
                        exit;
                    // a card opens in view mode, so unlocking the groups is not enough:
                    // reopen the page in edit mode with the fields unlocked
                    CurrPage.Close();
                    SetupPage.SetEditMode(true);
                    SetupPage.Editable(true);
                    SetupPage.Run();
                end;
            }
            action("I2I Lock Settings")
            {
                ApplicationArea = All;
                Caption = 'Done Editing';
                ToolTip = 'Lock the fields again. Your changes are already saved.';
                Image = Approve;
                Visible = IsEditMode;

                trigger OnAction()
                begin
                    IsEditMode := false;
                    CurrPage.Update(true);
                end;
            }
            action("I2I Test Connection")
            {
                ApplicationArea = All;
                Caption = 'Test Connection';
                ToolTip = 'Asks Infinite for a new access token with the Client ID and Client Secret, to check that authorization works.';
                Image = ValidateEmailLoggingSetup;

                trigger OnAction()
                var
                    APIClient: Codeunit "I2I E-Invoice API Client";
                begin
                    CurrPage.SaveRecord();
                    APIClient.TestConnection();
                    CurrPage.Update(false);
                end;
            }
            action("I2I Create Job Queue Entries")
            {
                ApplicationArea = All;
                Caption = 'Create Job Queue Entries';
                ToolTip = 'Creates the recurring jobs for sending e-invoices and retrieving reports.';
                Image = Setup;

                trigger OnAction()
                var
                    JobQueueCreator: Codeunit "I2I E-Invoice Job Queue Create";
                begin
                    JobQueueCreator.CreateJobQueueEntries();
                    Message(JobQueueCreatedMsg);
                end;
            }
            action("I2I Job Queue Entries")
            {
                ApplicationArea = All;
                Caption = 'Job Queue Entries';
                ToolTip = 'Opens the job queue entries that send e-invoices and retrieve the Infinite reports.';
                Image = JobListSetup;

                trigger OnAction()
                var
                    JobQueueEntry: Record "Job Queue Entry";
                begin
                    // the E-Invoice jobs all run the E-Invoice Job Queue Runner (Parameter SEND or REPORT)
                    JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
                    JobQueueEntry.SetRange("Object ID to Run", Codeunit::"I2I E-Invoice Job Queue Runner");
                    Page.Run(Page::"Job Queue Entries", JobQueueEntry);
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Process';

                actionref(EditSettings_Promoted; "I2I Edit Settings") { }
                actionref(LockSettings_Promoted; "I2I Lock Settings") { }
                actionref(TestConnection_Promoted; "I2I Test Connection") { }
                actionref(CreateJobQueueEntries_Promoted; "I2I Create Job Queue Entries") { }
                actionref(JobQueueEntries_Promoted; "I2I Job Queue Entries") { }
            }
        }
    }
    trigger OnOpenPage()
    begin
        Rec.Reset();
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
        if Rec.ApplyMissingDefaults() then
            Rec.Modify();
    end;

    trigger OnAfterGetRecord()
    begin
        UpdateTestEnvironment();
        if Rec.HasClientSecret() then
            I2IClientSecretText := '********'
        else
            I2IClientSecretText := '';
    end;

    procedure SetEditMode(NewEditMode: Boolean)
    begin
        IsEditMode := NewEditMode;
    end;

    local procedure UpdateTestEnvironment()
    begin
        // testing fields can only be used outside PROD
        IsTestEnvironment := Rec."I2I Environment" <> Rec."I2I Environment"::PROD;
    end;

    var
        I2IClientSecretText: Text;
        IsTestEnvironment: Boolean;
        // fields are read-only until the user chooses Edit Settings; resets every time the page opens
        IsEditMode: Boolean;
        EditSettingsQst: Label 'These settings control every e-invoice sent to Infinite (environment: %1). Unlock them for editing?', Comment = '%1 = environment';
        JobQueueCreatedMsg: Label 'E-Invoice Job Queue entries have been created or already exist.';
}
