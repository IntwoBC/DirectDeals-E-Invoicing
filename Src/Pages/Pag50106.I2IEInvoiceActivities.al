page 50106 "I2I E-Invoice Activities"
{
    // Role center part: one tile per E-Invoice Status. Clicking a tile opens
    // Posted Sales Invoices / Posted Sales Credit Memos filtered on that status.
    Caption = 'E-Invoice';
    PageType = CardPart;
    SourceTable = "I2I E-Invoice Cue";
    RefreshOnActivate = true;
    ShowFilter = false;

    layout
    {
        area(Content)
        {
            cuegroup(SalesInvoices)
            {
                Caption = 'E-Invoice - Posted Sales Invoices';
                field("Invoices Pending"; Rec."Invoices Pending")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales invoices with E-Invoice Status Open. Click to open them.';
                }
                field("Invoices In Progress"; Rec."Invoices In Progress")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales invoices with E-Invoice Status In Progress. Click to open them.';
                }
                field("Invoices Processed"; Rec."Invoices Processed")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales invoices with E-Invoice Status Processed. Click to open them.';
                }
                field("Invoices Failed"; Rec."Invoices Failed")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales invoices with E-Invoice Status Failed. Click to open them.';
                    StyleExpr = InvoicesFailedStyle;
                }
                field("Invoices Error"; Rec."Invoices Error")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales invoices with E-Invoice Status Error. Click to open them.';
                    StyleExpr = InvoicesErrorStyle;
                }
            }
            cuegroup(SalesCrMemos)
            {
                Caption = 'E-Invoice - Posted Sales Credit Memos';
                field("Cr. Memos Pending"; Rec."Cr. Memos Pending")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales credit memos with E-Invoice Status Open. Click to open them.';
                }
                field("Cr. Memos In Progress"; Rec."Cr. Memos In Progress")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales credit memos with E-Invoice Status In Progress. Click to open them.';
                }
                field("Cr. Memos Processed"; Rec."Cr. Memos Processed")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales credit memos with E-Invoice Status Processed. Click to open them.';
                }
                field("Cr. Memos Failed"; Rec."Cr. Memos Failed")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales credit memos with E-Invoice Status Failed. Click to open them.';
                    StyleExpr = CrMemosFailedStyle;
                }
                field("Cr. Memos Error"; Rec."Cr. Memos Error")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of posted sales credit memos with E-Invoice Status Error. Click to open them.';
                    StyleExpr = CrMemosErrorStyle;
                }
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
    end;

    trigger OnAfterGetRecord()
    begin
        // red tiles when something needs attention
        Rec.CalcFields("Invoices Failed", "Invoices Error", "Cr. Memos Failed", "Cr. Memos Error");
        InvoicesFailedStyle := GetStyle(Rec."Invoices Failed");
        InvoicesErrorStyle := GetStyle(Rec."Invoices Error");
        CrMemosFailedStyle := GetStyle(Rec."Cr. Memos Failed");
        CrMemosErrorStyle := GetStyle(Rec."Cr. Memos Error");
    end;

    local procedure GetStyle(DocCount: Integer): Text
    begin
        if DocCount > 0 then
            exit('Unfavorable');
        exit('Favorable');
    end;

    var
        InvoicesFailedStyle: Text;
        InvoicesErrorStyle: Text;
        CrMemosFailedStyle: Text;
        CrMemosErrorStyle: Text;
}
