page 50101 "I2I E-Invoice Log Entires"
{
    ApplicationArea = All;
    Caption = 'E-Invoice Log Entries';
    PageType = List;
    SourceTable = "I2I E-Invoice Log Entry";
    SourceTableView = sorting("I2I Entry No.") order(descending);
    UsageCategory = Lists;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Entries)
            {
                field("I2I Entry No."; Rec."I2I Entry No.")
                {
                    ToolTip = 'Specifies the number of the log entry.';
                }
                field("I2I Entry Date Time"; Rec."I2I Entry Date Time")
                {
                    ToolTip = 'Specifies when the entry was created.';
                }
                field("I2I Document Type"; Rec."I2I Document Type")
                {
                    ToolTip = 'Specifies whether the entry belongs to an invoice or a credit memo.';
                }
                field("I2I Document No."; Rec."I2I Document No.")
                {
                    ToolTip = 'Specifies the posted document. Choose the value to open the document.';

                    trigger OnDrillDown()
                    begin
                        ShowDocument();
                    end;
                }
                field("I2I Event Type"; Rec."I2I Event Type")
                {
                    ToolTip = 'Specifies what happened in this step.';
                }
                field("I2I Status"; Rec."I2I Status")
                {
                    Caption = 'Status After Event';
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies the status after this step. Red means an error or rejection, green means delivered, yellow means no answer for more than 15 minutes.';
                }
                field("I2I Message"; Rec."I2I Message")
                {
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies the result or error message. Choose the value to read the full text.';

                    trigger OnDrillDown()
                    begin
                        ShowFullMessage();
                    end;
                }
                field("I2I HTTP Status Code"; Rec."I2I HTTP Status Code")
                {
                    ToolTip = 'Specifies the HTTP status code returned by Infinite.';
                }
                field("I2I Attempt Count"; Rec."I2I Attempt Count")
                {
                    ToolTip = 'Specifies the attempt number. A technical retry keeps the Client Transmission ID and increases this number.';
                }
                field("I2I Client Transmission ID"; Rec."I2I Client Transmission ID")
                {
                    ToolTip = 'Specifies our own ID for the submission (X-EDI-ClientTransmissionId).';
                }
                field("I2I Transmission ID"; Rec."I2I Transmission ID")
                {
                    ToolTip = 'Specifies the transmission ID that Infinite returned for the submission.';
                }
                field("I2I Event ID"; Rec."I2I Event ID")
                {
                    ToolTip = 'Specifies the queue event ID of the report, used to acknowledge it.';
                }
                field("I2I UserID"; Rec."I2I UserID")
                {
                    ToolTip = 'Specifies the user who created the entry.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action("I2I Show Full Message")
            {
                Caption = 'Show Full Message';
                Image = ErrorLog;
                Enabled = HasMessage;
                ToolTip = 'Read the complete message of the selected entry.';

                trigger OnAction()
                begin
                    ShowFullMessage();
                end;
            }
            action("I2I View Request Payload")
            {
                Caption = 'View Request Payload';
                Image = View;
                Enabled = HasRequestPayload;
                ToolTip = 'View the JSON that was sent to Infinite.';

                trigger OnAction()
                begin
                    ShowPayload(Rec.FieldNo("I2I Request Payload"), RequestLbl);
                end;
            }
            action("I2I View Response Payload")
            {
                Caption = 'View Response Payload';
                Image = View;
                Enabled = HasResponsePayload;
                ToolTip = 'View the response that Infinite returned to the submission.';

                trigger OnAction()
                begin
                    ShowPayload(Rec.FieldNo("I2I Response Payload"), ResponseLbl);
                end;
            }
            action("I2I View Report Payload")
            {
                Caption = 'View Report Payload';
                Image = View;
                Enabled = HasReportPayload;
                ToolTip = 'View the processing report that Infinite sent back.';

                trigger OnAction()
                begin
                    ShowPayload(Rec.FieldNo("I2I Report Payload"), ReportLbl);
                end;
            }
        }
        area(Navigation)
        {
            action("I2I Show Document")
            {
                Caption = 'Show Document';
                Image = Document;
                Enabled = HasDocument;
                ToolTip = 'Open the posted invoice or credit memo of the selected entry.';

                trigger OnAction()
                begin
                    ShowDocument();
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Process';

                actionref(ShowFullMessage_Promoted; "I2I Show Full Message") { }
                actionref(ShowDocument_Promoted; "I2I Show Document") { }
            }
            group(Category_Payloads)
            {
                Caption = 'Payloads';

                actionref(ViewRequest_Promoted; "I2I View Request Payload") { }
                actionref(ViewResponse_Promoted; "I2I View Response Payload") { }
                actionref(ViewReport_Promoted; "I2I View Report Payload") { }
            }
        }
    }

    var
        StatusStyle: Text;
        HasMessage: Boolean;
        HasDocument: Boolean;
        HasRequestPayload: Boolean;
        HasResponsePayload: Boolean;
        HasReportPayload: Boolean;
        RequestLbl: Label 'Request';
        ResponseLbl: Label 'Response';
        ReportLbl: Label 'Report';
        NoPayloadMsg: Label 'This log entry has no %1 payload.', Comment = '%1 = Request, Response or Report';
        PayloadTitleLbl: Label '%1 payload - entry %2', Comment = '%1 = Request, Response or Report, %2 = entry number';
        MessageTitleLbl: Label 'Message - entry %1', Comment = '%1 = entry number';
        DocumentNotFoundMsg: Label 'Posted document %1 was not found.', Comment = '%1 = document number';

    trigger OnAfterGetRecord()
    begin
        StatusStyle := GetStatusStyle();
    end;

    trigger OnAfterGetCurrRecord()
    var
        LogEntry: Record "I2I E-Invoice Log Entry";
    begin
        LogEntry := Rec;
        LogEntry.CalcFields("I2I Request Payload", "I2I Response Payload", "I2I Report Payload");
        HasRequestPayload := LogEntry."I2I Request Payload".HasValue();
        HasResponsePayload := LogEntry."I2I Response Payload".HasValue();
        HasReportPayload := LogEntry."I2I Report Payload".HasValue();
        HasMessage := Rec."I2I Message" <> '';
        HasDocument := Rec."I2I Document No." <> '';
    end;

    local procedure ShowPayload(PayloadFieldNo: Integer; PayloadName: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        TypeHelper: Codeunit "Type Helper";
        PayloadViewer: Page "I2I E-Invoice Payload Viewer";
        InStr: InStream;
        PayloadText: Text;
    begin
        TempBlob.FromRecord(Rec, PayloadFieldNo);
        if not TempBlob.HasValue() then begin
            Message(NoPayloadMsg, LowerCase(PayloadName));
            exit;
        end;

        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        PayloadText := TypeHelper.ReadAsTextWithSeparator(InStr, TypeHelper.LFSeparator());

        PayloadViewer.SetContent(StrSubstNo(PayloadTitleLbl, PayloadName, Rec."I2I Entry No."), PayloadText, StrSubstNo('%1-%2-%3.json', Rec."I2I Document No.", Rec."I2I Entry No.", LowerCase(PayloadName)));
        PayloadViewer.RunModal();
    end;

    local procedure ShowFullMessage()
    var
        TypeHelper: Codeunit "Type Helper";
        PayloadViewer: Page "I2I E-Invoice Payload Viewer";
    begin
        if Rec."I2I Message" = '' then
            exit;

        PayloadViewer.SetContent(StrSubstNo(MessageTitleLbl, Rec."I2I Entry No."), Rec."I2I Message".Replace('; ', TypeHelper.LFSeparator()), '');
        PayloadViewer.RunModal();
    end;

    local procedure ShowDocument()
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
    begin
        if Rec."I2I Document No." = '' then
            exit;

        case Rec."I2I Document Type" of
            Rec."I2I Document Type"::Invoice:
                if SalesInvoiceHeader.Get(Rec."I2I Document No.") then begin
                    Page.Run(Page::"Posted Sales Invoice", SalesInvoiceHeader);
                    exit;
                end;
            Rec."I2I Document Type"::"Credit Memo":
                if SalesCrMemoHeader.Get(Rec."I2I Document No.") then begin
                    Page.Run(Page::"Posted Sales Credit Memo", SalesCrMemoHeader);
                    exit;
                end;
        end;
        Message(DocumentNotFoundMsg, Rec."I2I Document No.");
    end;

    local procedure GetStatusStyle(): Text
    var
        LaterEntry: Record "I2I E-Invoice Log Entry";
        LastChange: DateTime;
        OverdueAfter: Duration;
    begin
        case Rec."I2I Status" of
            Rec."I2I Status"::Processed:
                exit('Favorable');
            Rec."I2I Status"::Failed, Rec."I2I Status"::Error:
                exit('Unfavorable');
            Rec."I2I Status"::"In Progress":
                begin
                    OverdueAfter := 15 * 60 * 1000;
                    LastChange := Rec.SystemModifiedAt;
                    if LastChange = 0DT then
                        LastChange := Rec."I2I Entry Date Time";
                    if (LastChange <> 0DT) and (CurrentDateTime() - LastChange > OverdueAfter) then begin
                        LaterEntry.SetRange("I2I Document Type", Rec."I2I Document Type");
                        LaterEntry.SetRange("I2I Document No.", Rec."I2I Document No.");
                        LaterEntry.SetFilter("I2I Entry No.", '>%1', Rec."I2I Entry No.");
                        LaterEntry.SetFilter("I2I Event Type", '<>%1', LaterEntry."I2I Event Type"::Preview);
                        if LaterEntry.IsEmpty() then
                            exit('Ambiguous');
                    end;
                    exit('StandardAccent');
                end;
        end;
        exit('Standard');
    end;
}