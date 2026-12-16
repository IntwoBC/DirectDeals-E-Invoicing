pageextension 50105 "I2I Posted Sales Invoices" extends "Posted Sales Invoices"
{
    layout
    {
        addafter("Remaining Amount")
        {
            field("E-Invoice Status"; Rec."I2I E-Invoice Status")
            {
                ApplicationArea = All;
                StyleExpr = EInvoiceStatusStyle;
                ToolTip = 'Specifies the value of the E-Invoice Status field.';
            }
        }
    }
    actions
    {
        addlast("&Invoice")
        {
            action("I2I Revalidate E-Invoice")
            {
                ApplicationArea = All;
                Caption = 'Revalidate E-Invoice';
                ToolTip = 'Revalidate the selected posted invoices with E-Invoice Status Error or Failed, and reopen the valid ones for Job Queue processing.';
                Image = Refresh;

                trigger OnAction()
                var
                    InvoiceHeader: Record "Sales Invoice Header";
                    Validator: Codeunit "I2I E-Invoice Validator";
                    Sender: Codeunit "I2I E-Invoice Sender";
                    LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
                    InvoiceNos: List of [Code[20]];
                    InvoiceNo: Code[20];
                    Errors: List of [Text];
                    BlockReason: Text;
                    Problems: TextBuilder;
                    ReopenedCount: Integer;
                    SkippedCount: Integer;
                begin
                    // all selected lines; only Error and Failed can be revalidated
                    CurrPage.SetSelectionFilter(InvoiceHeader);
                    InvoiceHeader.SetFilter("I2I E-Invoice Status", '%1|%2', InvoiceHeader."I2I E-Invoice Status"::Error, InvoiceHeader."I2I E-Invoice Status"::Failed);
                    if InvoiceHeader.FindSet() then
                        repeat
                            InvoiceNos.Add(InvoiceHeader."No.");
                        until InvoiceHeader.Next() = 0;
                    if InvoiceNos.Count() = 0 then begin
                        Message(NothingToRevalidateMsg);
                        exit;
                    end;

                    // collected first, because reopening changes the status the filter uses
                    foreach InvoiceNo in InvoiceNos do begin
                        Clear(Errors);
                        if not LogMgt.CanSendAgain(Enum::"Sales Document Type"::Invoice, InvoiceNo, BlockReason) then begin
                            Problems.AppendLine(StrSubstNo(InvoiceProblemTxt, InvoiceNo, BlockReason));
                            SkippedCount += 1;
                        end else
                            if not Validator.ValidateInvoice(InvoiceNo, Errors) then begin
                                Problems.AppendLine(StrSubstNo(InvoiceProblemTxt, InvoiceNo, Validator.FormatValidationErrors(Errors)));
                                SkippedCount += 1;
                            end else begin
                                Sender.ReopenDocumentForFTA(Enum::"Sales Document Type"::Invoice, InvoiceNo);
                                Commit();
                                ReopenedCount += 1;
                            end;
                    end;
                    CurrPage.Update(false);

                    if SkippedCount = 0 then
                        Message(InvoicesReopenedMsg, ReopenedCount)
                    else
                        Message(InvoicesResultMsg, ReopenedCount, SkippedCount, Problems.ToText());
                end;
            }
        }
        // show Revalidate on the Home tab of the action bar
        addlast(Category_Process)
        {
            actionref("I2I Revalidate E-Invoice_Promoted"; "I2I Revalidate E-Invoice") { }
        }
    }
    views
    {
        addafter(OnlyCancelled)
        {
            view(Processed)
            {
                Caption = 'E-Invoice Processed';
                Filters = where("I2I E-Invoice Status" = const("I2I E-Invoice Status"::Processed));
            }
            view(Error)
            {
                Caption = 'E-Invoice Error';
                Filters = where("I2I E-Invoice Status" = const("I2I E-Invoice Status"::Error));
            }
            view(Pending)
            {
                Caption = 'E-Invoice Pending';
                Filters = where("I2I E-Invoice Status" = const("I2I E-Invoice Status"::Open));
            }
        }
    }

    var
        EInvoiceStatusStyle: Text;
        NothingToRevalidateMsg: Label 'None of the selected invoices has E-Invoice Status Error or Failed.';
        InvoicesReopenedMsg: Label '%1 invoice(s) passed validation and are now Open for Job Queue processing.', Comment = '%1 = number of invoices';
        InvoicesResultMsg: Label '%1 invoice(s) passed validation and are now Open for Job Queue processing.\%2 invoice(s) were not reopened:\%3', Comment = '%1 = reopened, %2 = skipped, %3 = reasons';
        InvoiceProblemTxt: Label '%1: %2', Locked = true;

    trigger OnAfterGetRecord()
    begin
        case Rec."I2I E-Invoice Status" of
            Rec."I2I E-Invoice Status"::Processed:
                EInvoiceStatusStyle := 'Favorable';
            Rec."I2I E-Invoice Status"::Failed, Rec."I2I E-Invoice Status"::Error:
                EInvoiceStatusStyle := 'Unfavorable';
            Rec."I2I E-Invoice Status"::"In Progress":
                EInvoiceStatusStyle := 'StandardAccent';
            else
                EInvoiceStatusStyle := 'Standard';
        end;
    end;
}
