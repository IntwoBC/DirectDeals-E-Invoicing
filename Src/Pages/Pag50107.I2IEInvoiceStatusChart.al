page 50107 "I2I E-Invoice Status Chart"
{
    // Role center chart: number of posted sales invoices and credit memos per E-Invoice Status,
    // read from the E-Invoice Cue table. Clicking a column opens the matching documents.
    Caption = 'E-Invoice Status';
    PageType = CardPart;
    SourceTable = "I2I E-Invoice Cue";
    DeleteAllowed = false;
    InsertAllowed = false;
    RefreshOnActivate = true;

    layout
    {
        area(Content)
        {
            usercontrol(BusinessChart; BusinessChart)
            {
                ApplicationArea = All;

                trigger DataPointClicked(Point: JsonObject)
                begin
                    BusinessChartBuffer.SetDrillDownIndexes(Point);
                    OpenDocuments(BusinessChartBuffer."Drill-Down Measure Index", BusinessChartBuffer."Drill-Down X Index");
                end;

                trigger DataPointDoubleClicked(Point: JsonObject)
                begin
                end;

                trigger AddInReady()
                begin
                    IsChartAddInReady := true;
                    UpdateChart();
                end;

                trigger Refresh()
                begin
                    UpdateChart();
                end;
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(RefreshChart)
            {
                ApplicationArea = All;
                Caption = 'Refresh';
                Image = Refresh;
                ToolTip = 'Recount the documents per E-Invoice Status.';

                trigger OnAction()
                begin
                    UpdateChart();
                end;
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

    trigger OnAfterGetCurrRecord()
    begin
        UpdateChart();
    end;

    var
        BusinessChartBuffer: Record "Business Chart Buffer";
        IsChartAddInReady: Boolean;
        StatusLbl: Label 'E-Invoice Status';
        InvoicesLbl: Label 'Sales Invoices';
        CrMemosLbl: Label 'Sales Credit Memos';
        PendingLbl: Label 'Pending';
        InProgressLbl: Label 'In Progress';
        ProcessedLbl: Label 'Processed';
        FailedLbl: Label 'Failed';
        ErrorLbl: Label 'Error';

    local procedure UpdateChart()
    begin
        if not IsChartAddInReady then
            exit;
        if not Rec.Get() then
            exit;
        Rec.CalcFields(
            "Invoices Pending", "Invoices In Progress", "Invoices Processed", "Invoices Failed", "Invoices Error",
            "Cr. Memos Pending", "Cr. Memos In Progress", "Cr. Memos Processed", "Cr. Memos Failed", "Cr. Memos Error");

        BusinessChartBuffer.Initialize();
        // measure 0 = invoices, measure 1 = credit memos
        BusinessChartBuffer.AddIntegerMeasure(InvoicesLbl, 1, Enum::"Business Chart Type"::Column);
        BusinessChartBuffer.AddIntegerMeasure(CrMemosLbl, 2, Enum::"Business Chart Type"::Column);
        // x-axis 0..4 = Pending, In Progress, Processed, Failed, Error
        BusinessChartBuffer.SetXAxis(StatusLbl, BusinessChartBuffer."Data Type"::String);
        AddStatusColumn(0, PendingLbl, Rec."Invoices Pending", Rec."Cr. Memos Pending");
        AddStatusColumn(1, InProgressLbl, Rec."Invoices In Progress", Rec."Cr. Memos In Progress");
        AddStatusColumn(2, ProcessedLbl, Rec."Invoices Processed", Rec."Cr. Memos Processed");
        AddStatusColumn(3, FailedLbl, Rec."Invoices Failed", Rec."Cr. Memos Failed");
        AddStatusColumn(4, ErrorLbl, Rec."Invoices Error", Rec."Cr. Memos Error");
        BusinessChartBuffer.UpdateChart(CurrPage.BusinessChart);
    end;

    local procedure AddStatusColumn(XIndex: Integer; StatusCaption: Text; InvoiceCount: Integer; CrMemoCount: Integer)
    begin
        BusinessChartBuffer.AddColumn(StatusCaption);
        BusinessChartBuffer.SetValueByIndex(0, XIndex, InvoiceCount);
        BusinessChartBuffer.SetValueByIndex(1, XIndex, CrMemoCount);
    end;

    // opens Posted Sales Invoices or Posted Sales Credit Memos filtered on the clicked status
    local procedure OpenDocuments(MeasureIndex: Integer; XIndex: Integer)
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
        Status: Enum "I2I E-Invoice Status";
    begin
        case XIndex of
            0:
                Status := Status::Open;
            1:
                Status := Status::"In Progress";
            2:
                Status := Status::Processed;
            3:
                Status := Status::Failed;
            4:
                Status := Status::Error;
            else
                exit;
        end;
        if MeasureIndex = 0 then begin
            SalesInvoiceHeader.SetRange("I2I E-Invoice Status", Status);
            Page.Run(Page::"Posted Sales Invoices", SalesInvoiceHeader);
        end else begin
            SalesCrMemoHeader.SetRange("I2I E-Invoice Status", Status);
            Page.Run(Page::"Posted Sales Credit Memos", SalesCrMemoHeader);
        end;
    end;
}
