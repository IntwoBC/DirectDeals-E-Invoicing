pageextension 50100 "I2I Posted Sales Invoice" extends "Posted Sales Invoice"
{
    layout
    {
        addlast(General)
        {
            field("E-Invoice Status"; Rec."I2I E-Invoice Status")
            {
                ApplicationArea = All;
                StyleExpr = EInvoiceStatusStyle;
                ToolTip = 'Specifies the value of the E-Invoice Status field.', Comment = '%';
            }
            field("I2I Send to FTA"; Rec."I2I Send to FTA")
            {
                ApplicationArea = All;
                Editable = false;
                ToolTip = 'Specifies that this posted invoice uses the No. Series from E-Invoice Setup, so the job queue sends it to FTA.';
            }
        }
    }
    actions
    {
        addlast(Processing)
        {
            group("E-Invoicing")
            {
                Caption = 'E-Invoicing';
                Image = Export;
                action("I2I Revalidate E-Invoice")
                {
                    ApplicationArea = All;
                    Caption = 'Revalidate E-Invoice';
                    ToolTip = 'Revalidate the posted invoice and reopen it for Job Queue processing.';
                    Image = Refresh;
                    Enabled = CanRevalidate;

                    trigger OnAction()
                    var
                        InvoiceHeader: Record "Sales Invoice Header";
                        Validator: Codeunit "I2I E-Invoice Validator";
                        Sender: Codeunit "I2I E-Invoice Sender";
                        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
                        Errors: List of [Text];
                        BlockReason: Text;
                    begin
                        if not InvoiceHeader.Get(Rec."No.") then
                            exit;
                        if not LogMgt.CanSendAgain(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.", BlockReason) then begin
                            Message(BlockReason);
                            exit;
                        end;
                        if not (InvoiceHeader."I2I E-Invoice Status" in [InvoiceHeader."I2I E-Invoice Status"::Error, InvoiceHeader."I2I E-Invoice Status"::Failed]) then
                            exit;

                        if not Validator.ValidateInvoice(InvoiceHeader."No.", Errors) then begin
                            Message(InvoiceValidationErrorsMsg, Validator.FormatValidationErrors(Errors));
                            exit;
                        end;

                        Sender.ReopenDocumentForFTA(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.");
                        Commit();
                        CurrPage.Update(false);

                        Message(InvoiceReopenedMsg);
                    end;
                }
                action("I2I Process E-Invoice Now")
                {
                    ApplicationArea = All;
                    // testing only: hidden when the setup environment is PROD
                    Visible = IsTestEnvironment;
                    Caption = 'Process E-Invoice Now';
                    ToolTip = 'Immediately submit this posted invoice to the configured e-invoice service. This sends a real request.';
                    Image = SendTo;
                    Enabled = CanProcess;

                    trigger OnAction()
                    var
                        InvoiceHeader: Record "Sales Invoice Header";
                        Setup: Record "I2I E-Invoice Setup";
                        Sender: Codeunit "I2I E-Invoice Sender";
                        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
                        BlockReason: Text;
                    begin
                        if not Confirm(ConfirmProcessNowQst, false) then
                            exit;
                        if not InvoiceHeader.Get(Rec."No.") then
                            exit;
                        if not LogMgt.CanSendAgain(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.", BlockReason) then begin
                            Message(BlockReason);
                            exit;
                        end;
                        if InvoiceHeader."I2I E-Invoice Status" = InvoiceHeader."I2I E-Invoice Status"::" " then begin
                            if not Setup.Get() then begin
                                Message(NonProdRequiredMsg);
                                exit;
                            end;
                            if Setup."I2I Environment" = Setup."I2I Environment"::PROD then begin
                                Message(NonProdRequiredMsg);
                                exit;
                            end;
                        end else
                            if InvoiceHeader."I2I E-Invoice Status" <> InvoiceHeader."I2I E-Invoice Status"::Open then begin
                                Message(ManualProcessStatusMsg);
                                exit;
                            end;

                        Sender.UpdateDocumentStatus(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.", Enum::"I2I E-Invoice Status"::Open);
                        Commit();
                        Sender.ProcessSingleDocument(Enum::"Sales Document Type"::Invoice, Rec."No.");
                        if not InvoiceHeader.Get(Rec."No.") then
                            Error(InvoiceNotFoundErr, Rec."No.");
                        CurrPage.Update(false);
                        Message(ProcessingFinishedMsg, Format(InvoiceHeader."I2I E-Invoice Status"));
                    end;
                }
                action("I2I Reset E-Invoice to Open")
                {
                    ApplicationArea = All;
                    // testing only: hidden when the setup environment is PROD
                    Visible = IsTestEnvironment;
                    Caption = 'Reset to Open';
                    ToolTip = 'Reset a failed e-invoice for another Job Queue attempt.';
                    Image = ReOpen;
                    //Enabled = CanReset;

                    trigger OnAction()
                    var
                        InvoiceHeader: Record "Sales Invoice Header";
                        LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
                        Sender: Codeunit "I2I E-Invoice Sender";
                        BlockReason: Text;
                    begin
                        if not InvoiceHeader.Get(Rec."No.") then
                            exit;
                        // if not (InvoiceHeader."I2I E-Invoice Status" in [InvoiceHeader."I2I E-Invoice Status"::Error, InvoiceHeader."I2I E-Invoice Status"::Failed]) then
                        //     exit;
                        if not LogMgt.CanSendAgain(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.", BlockReason) then begin
                            Message(BlockReason);
                            exit;
                        end;

                        LogMgt.ResetDocumentForRetry(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.");
                        Sender.ReopenDocumentForFTA(Enum::"Sales Document Type"::Invoice, InvoiceHeader."No.");
                        Commit();
                        CurrPage.Update(false);
                    end;
                }
                action("I2I E-Invoice Log Entries")
                {
                    ApplicationArea = All;
                    Caption = 'E-Invoice Log Entries';
                    ToolTip = 'View the e-invoice log entries for this posted invoice.';
                    Image = Log;

                    trigger OnAction()
                    var
                        LogEntry: Record "I2I E-Invoice Log Entry";
                    begin
                        LogEntry.SetRange("I2I Document Type", Enum::"Sales Document Type"::Invoice);
                        LogEntry.SetRange("I2I Document No.", Rec."No.");
                        Page.Run(Page::"I2I E-Invoice Log Entires", LogEntry);
                    end;
                }
                action("I2I E-Invoice Preview")
                {
                    ApplicationArea = All;
                    Caption = 'E-Invoice Preview';
                    ToolTip = 'Show the e-invoice as Infinite receives it: invoice details, payment, seller, buyer, lines and tax, with the errors of each line. If no JSON exists yet, it is built now and logged as a preview entry. Nothing is sent.';
                    Image = PreviewChecks;

                    trigger OnAction()
                    var
                        PreviewMgt: Codeunit "I2I E-Inv. Preview Mgt.";
                    begin
                        PreviewMgt.OpenPreview(Enum::"Sales Document Type"::Invoice, Rec."No.");
                    end;
                }
                action("I2I Export Invoice JSON")
                {
                    ApplicationArea = All;
                    // testing only: hidden when the setup environment is PROD
                    Visible = IsTestEnvironment;
                    Caption = 'Export E-Invoice JSON';
                    ToolTip = 'Export the posted sales invoice as an e-invoice JSON file.';
                    Image = Export;

                    trigger OnAction()
                    var
                        JSONExport: Codeunit "I2I E-Inv. JSON Export";
                        DocumentType: Enum "Sales Document Type";
                    begin
                        JSONExport.ExportJSON(Rec."No.", DocumentType::Invoice);
                    end;
                }
                action("I2I Check E-Invoice Report")
                {
                    ApplicationArea = All;
                    Caption = 'Check E-Invoice Report';
                    ToolTip = 'Pull the reports waiting at Infinite now and update the status.';
                    Image = Refresh;
                    Enabled = CanCheckReport;

                    trigger OnAction()
                    begin
                        Codeunit.Run(Codeunit::"I2I E-Invoice Report Job");
                        Rec.Get(Rec."No.");
                        CurrPage.Update(false);
                        Message(ReportCheckedMsg, Format(Rec."I2I E-Invoice Status"));
                    end;
                }
            }
        }
        // show the E-Invoicing actions on the Home tab of the action bar
        addlast(Category_Process)
        {
            group("I2I E-Invoicing_Promoted")
            {
                Caption = 'E-Invoicing';
                Image = ElectronicDoc;

                actionref("I2I Revalidate E-Invoice_Promoted"; "I2I Revalidate E-Invoice") { }
                actionref("I2I Process E-Invoice Now_Promoted"; "I2I Process E-Invoice Now") { }
                actionref("I2I Reset E-Invoice to Open_Promoted"; "I2I Reset E-Invoice to Open") { }
                actionref("I2I E-Invoice Log Entries_Promoted"; "I2I E-Invoice Log Entries") { }
                actionref("I2I E-Invoice Preview_Promoted"; "I2I E-Invoice Preview") { }
                actionref("I2I Export Invoice JSON_Promoted"; "I2I Export Invoice JSON") { }
                actionref("I2I Check E-Invoice Report_Promoted"; "I2I Check E-Invoice Report") { }
            }
        }
    }
    var
        IsTestEnvironment: Boolean;
        EInvoiceStatusStyle: Text;
        CanRevalidate: Boolean;
        CanReset: Boolean;
        CanProcess: Boolean;
        CanCheckReport: Boolean;
        InvoiceValidationErrorsMsg: Label 'The invoice still has validation errors:\%1';
        InvoiceReopenedMsg: Label 'The invoice passed validation and is now Open for Job Queue processing.';
        ConfirmProcessNowQst: Label 'Send this invoice now to the configured e-invoice service?';
        NonProdRequiredMsg: Label 'A setup record with a non-PROD environment is required to manually process an invoice with blank E-Invoice Status.';
        ManualProcessStatusMsg: Label 'The invoice must have blank or Open E-Invoice Status to process manually.';
        ProcessingFinishedMsg: Label 'Processing finished. Final E-Invoice Status: %1.', Comment = '%1 = final status';
        InvoiceNotFoundErr: Label 'Posted invoice %1 was not found.', Comment = '%1 = invoice number';
        ReportCheckedMsg: Label 'Report check finished. E-Invoice Status: %1.', Comment = '%1 = status';

    trigger OnOpenPage()
    var
        Setup: Record "I2I E-Invoice Setup";
    begin
        IsTestEnvironment := Setup.Get() and (Setup."I2I Environment" <> Setup."I2I Environment"::PROD);
    end;

    trigger OnAfterGetCurrRecord()
    var
        Setup: Record "I2I E-Invoice Setup";
    begin
        EInvoiceStatusStyle := GetEInvoiceStatusStyle();
        CanRevalidate := Rec."I2I E-Invoice Status" in [Rec."I2I E-Invoice Status"::Error, Rec."I2I E-Invoice Status"::Failed];
        CanReset := Rec."I2I E-Invoice Status" in [Rec."I2I E-Invoice Status"::Error, Rec."I2I E-Invoice Status"::Failed];
        CanProcess := Rec."I2I E-Invoice Status" = Rec."I2I E-Invoice Status"::Open;
        CanCheckReport := Rec."I2I E-Invoice Status" = Rec."I2I E-Invoice Status"::"In Progress";
        if Rec."I2I E-Invoice Status" = Rec."I2I E-Invoice Status"::" " then
            if Setup.Get() then
                CanProcess := Setup."I2I Environment" <> Setup."I2I Environment"::PROD;
    end;

    local procedure GetEInvoiceStatusStyle(): Text
    begin
        case Rec."I2I E-Invoice Status" of
            Rec."I2I E-Invoice Status"::Processed:
                exit('Favorable');
            Rec."I2I E-Invoice Status"::Failed, Rec."I2I E-Invoice Status"::Error:
                exit('Unfavorable');
            Rec."I2I E-Invoice Status"::"In Progress":
                exit('StandardAccent');
            else
                exit('Standard');
        end;
    end;
}
