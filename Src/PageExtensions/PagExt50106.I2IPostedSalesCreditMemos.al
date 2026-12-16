pageextension 50106 "I2I Posted Sales Credit Memos" extends "Posted Sales Credit Memos"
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
        addlast("&Credit Memo")
        {
            action("I2I Revalidate E-Invoice")
            {
                ApplicationArea = All;
                Caption = 'Revalidate E-Invoice';
                ToolTip = 'Revalidate the selected posted credit memos with E-Invoice Status Error or Failed, and reopen the valid ones for Job Queue processing.';
                Image = Refresh;

                trigger OnAction()
                var
                    CrMemoHeader: Record "Sales Cr.Memo Header";
                    Validator: Codeunit "I2I E-Invoice Validator";
                    Sender: Codeunit "I2I E-Invoice Sender";
                    LogMgt: Codeunit "I2I E-Invoice Log Mgt.";
                    CrMemoNos: List of [Code[20]];
                    CrMemoNo: Code[20];
                    Errors: List of [Text];
                    BlockReason: Text;
                    Problems: TextBuilder;
                    ReopenedCount: Integer;
                    SkippedCount: Integer;
                begin
                    // all selected lines; only Error and Failed can be revalidated
                    CurrPage.SetSelectionFilter(CrMemoHeader);
                    CrMemoHeader.SetFilter("I2I E-Invoice Status", '%1|%2', CrMemoHeader."I2I E-Invoice Status"::Error, CrMemoHeader."I2I E-Invoice Status"::Failed);
                    if CrMemoHeader.FindSet() then
                        repeat
                            CrMemoNos.Add(CrMemoHeader."No.");
                        until CrMemoHeader.Next() = 0;
                    if CrMemoNos.Count() = 0 then begin
                        Message(NothingToRevalidateMsg);
                        exit;
                    end;

                    // collected first, because reopening changes the status the filter uses
                    foreach CrMemoNo in CrMemoNos do begin
                        Clear(Errors);
                        if not LogMgt.CanSendAgain(Enum::"Sales Document Type"::"Credit Memo", CrMemoNo, BlockReason) then begin
                            Problems.AppendLine(StrSubstNo(CrMemoProblemTxt, CrMemoNo, BlockReason));
                            SkippedCount += 1;
                        end else
                            if not Validator.ValidateCreditMemo(CrMemoNo, Errors) then begin
                                Problems.AppendLine(StrSubstNo(CrMemoProblemTxt, CrMemoNo, Validator.FormatValidationErrors(Errors)));
                                SkippedCount += 1;
                            end else begin
                                Sender.ReopenDocumentForFTA(Enum::"Sales Document Type"::"Credit Memo", CrMemoNo);
                                Commit();
                                ReopenedCount += 1;
                            end;
                    end;
                    CurrPage.Update(false);

                    if SkippedCount = 0 then
                        Message(CrMemosReopenedMsg, ReopenedCount)
                    else
                        Message(CrMemosResultMsg, ReopenedCount, SkippedCount, Problems.ToText());
                end;
            }
        }
        addlast("&Credit Memo")
        {
            action("I2I Get Invoice Reference")
            {
                ApplicationArea = All;
                Caption = 'Get Invoice Reference';
                ToolTip = 'For the selected credit memos without Applies-to Doc. No. and without Invoice Reference, finds the original PSI invoice in the Sales Order Staging (by SOMS Order No.) and fills Invoice Reference.';
                Image = GetSourceDoc;

                trigger OnAction()
                var
                    CrMemoHeader: Record "Sales Cr.Memo Header";
                    InvoiceReference: Codeunit "I2I E-Inv. Invoice Reference";
                    NotFound: TextBuilder;
                    FilledCount: Integer;
                    SkippedCount: Integer;
                    NotFoundCount: Integer;
                begin
                    CurrPage.SetSelectionFilter(CrMemoHeader);
                    if CrMemoHeader.FindSet() then
                        repeat
                            // already linked to an invoice: nothing to fill
                            if (CrMemoHeader."Applies-to Doc. No." <> '') or (CrMemoHeader."I2I Invoice Reference" <> '') then
                                SkippedCount += 1
                            else
                                if InvoiceReference.FillInvoiceReference(CrMemoHeader) then
                                    FilledCount += 1
                                else begin
                                    NotFoundCount += 1;
                                    NotFound.AppendLine(StrSubstNo(NotFoundLineTxt, CrMemoHeader."No.", InvoiceReference.GetSOMSOrderNo(CrMemoHeader)));
                                end;
                        until CrMemoHeader.Next() = 0;
                    CurrPage.Update(false);

                    if NotFoundCount = 0 then
                        Message(InvoiceReferenceResultMsg, FilledCount, SkippedCount)
                    else
                        Message(InvoiceReferenceNotFoundMsg, FilledCount, SkippedCount, NotFoundCount, NotFound.ToText());
                end;
            }
        }
        // show Revalidate and Get Invoice Reference on the Home tab of the action bar
        addlast(Category_Process)
        {
            actionref("I2I Revalidate E-Invoice_Promoted"; "I2I Revalidate E-Invoice") { }
            actionref("I2I Get Invoice Reference_Promoted"; "I2I Get Invoice Reference") { }
        }
    }
    views
    {
        addlast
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
        NothingToRevalidateMsg: Label 'None of the selected credit memos has E-Invoice Status Error or Failed.';
        CrMemosReopenedMsg: Label '%1 credit memo(s) passed validation and are now Open for Job Queue processing.', Comment = '%1 = number of credit memos';
        CrMemosResultMsg: Label '%1 credit memo(s) passed validation and are now Open for Job Queue processing.\%2 credit memo(s) were not reopened:\%3', Comment = '%1 = reopened, %2 = skipped, %3 = reasons';
        CrMemoProblemTxt: Label '%1: %2', Locked = true;
        InvoiceReferenceResultMsg: Label 'Invoice Reference filled for %1 credit memo(s). %2 already had an Applies-to Doc. No. or Invoice Reference.', Comment = '%1 = filled, %2 = skipped';
        InvoiceReferenceNotFoundMsg: Label 'Invoice Reference filled for %1 credit memo(s). %2 already had an Applies-to Doc. No. or Invoice Reference.\No invoice found in the Sales Order Staging for %3 credit memo(s); fill them with Update Document:\%4', Comment = '%1 = filled, %2 = skipped, %3 = not found, %4 = list';
        NotFoundLineTxt: Label '%1 (SOMS Order No. %2)', Comment = '%1 = credit memo, %2 = SOMS order';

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
