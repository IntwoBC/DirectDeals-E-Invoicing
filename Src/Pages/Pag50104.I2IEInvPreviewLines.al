page 50104 "I2I E-Inv. Preview Lines"
{
    ApplicationArea = All;
    Caption = 'Sales Lines';
    PageType = ListPart;
    SourceTable = "I2I E-Inv. Preview Line";
    SourceTableView = where(Kind = const(Line));
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Item Num"; Rec."Item Num") { Caption = 'Line (ItemNum)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."Line No." div 10000 | JSON: InvoiceDetail.Item[].ItemNum | Data Type: number'; }
                field("Seller Item ID"; Rec."Seller Item ID") { Caption = 'No. (SellerItemID)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."No." (item lines only) | JSON: InvoiceDetail.Item[].SellerItemID | Data Type: string'; }
                field(Name; Rec.Name) { Caption = 'Name (Name)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line.Description | JSON: InvoiceDetail.Item[].Name | Data Type: string'; }
                field(Errors; Rec.Errors)
                {
                    StyleExpr = ErrorStyle;
                    ToolTip = 'Specifies the validation errors of this line. Choose the value to read them one per line.';

                    trigger OnDrillDown()
                    var
                        TypeHelper: Codeunit "Type Helper";
                    begin
                        if Rec.Errors <> '' then
                            Message('%1', Rec.Errors.Replace('; ', TypeHelper.LFSeparator()));
                    end;
                }
                field("Item Category"; Rec."Item Category") { Caption = 'Category (ItemCategory)'; ToolTip = 'Source Field: fixed in code: G for Item lines, S for G/L Account lines | JSON: InvoiceDetail.Item[].ItemCategory | Data Type: string'; }
                field("HS Code"; Rec."HS Code") { Caption = 'HS Code (HarmonisedSystemID)'; ToolTip = 'Source Field: Item."Tariff No." (dots removed) | JSON: InvoiceDetail.Item[].HarmonisedSystemID | Data Type: string'; }
                field(Quantity; Rec.Quantity) { Caption = 'Quantity (QuantityValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line.Quantity | JSON: InvoiceDetail.Item[].QuantityValue | Data Type: number'; }
                field("Unit of Measure"; Rec."Unit of Measure") { Caption = 'Unit (UnitOfMeasure)'; ToolTip = 'Source Field: Unit of Measure."International Standard Code" of Sales Inv./Cr.Memo Line."Unit of Measure Code"; C62 for G/L lines without a unit | JSON: InvoiceDetail.Item[].UnitOfMeasure | Data Type: string'; }
                field("Unit Price"; Rec."Unit Price") { Caption = 'Unit Price (UnitPriceValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."Unit Price" - "Line Discount Amount" / Quantity | JSON: InvoiceDetail.Item[].UnitPriceValue | Data Type: number'; }
                field("Discount per Unit"; Rec."Discount per Unit") { Caption = 'Discount per Unit (MonetaryNetAmountChange)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."Line Discount Amount" / Quantity | JSON: InvoiceDetail.Item[].AllowancesAndCharges.Item[].MonetaryNetAmountChange | Data Type: number'; }
                field("Net Value"; Rec."Net Value") { Caption = 'Net (MonetaryNetValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."Line Amount" | JSON: InvoiceDetail.Item[].MonetaryNetValue | Data Type: number'; }
                field("Tax Category"; Rec."Tax Category") { Caption = 'Tax Category (TaxCategoryCoded)'; ToolTip = 'Source Field: VAT Posting Setup."Tax Category" of the line''s VAT Bus./Prod. Posting Group | JSON: InvoiceDetail.Item[].TaxCategoryCoded | Data Type: string (S or Z)'; }
                field("Tax Percent"; Rec."Tax Percent") { Caption = 'Tax % (TaxPercent)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."VAT %" | JSON: InvoiceDetail.Item[].TaxPercent | Data Type: number'; }
                field("Tax Amount"; Rec."Tax Amount") { Caption = 'Tax (TaxAmount)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."Amount Including VAT" - "Line Amount" | JSON: InvoiceDetail.Item[].TaxAmount | Data Type: number'; }
                field("Gross Value"; Rec."Gross Value") { Caption = 'Gross (MonetaryGrossValue)'; ToolTip = 'Source Field: Sales Inv./Cr.Memo Line."Amount Including VAT" | JSON: InvoiceDetail.Item[].MonetaryGrossValue | Data Type: number'; }
                field("Exemption Code"; Rec."Exemption Code") { Caption = 'Exemption Code (LineExemptionReasonCode)'; ToolTip = 'Source Field: VAT Posting Setup."VAT Clause Code" (0% lines only) | JSON: InvoiceDetail.Item[].LineExemptionReasonCode | Data Type: string'; }
                field("BC Line No."; Rec."BC Line No.") { Visible = false; ToolTip = 'Specifies the Line No. of the posted line in Business Central.'; }
            }
        }
    }

    var
        ErrorStyle: Text;

    trigger OnAfterGetRecord()
    begin
        if Rec."Has Errors" then
            ErrorStyle := 'Unfavorable'
        else
            ErrorStyle := 'Standard';
    end;

    procedure SetLines(var Source: Record "I2I E-Inv. Preview Line")
    begin
        // the part has its own in-memory table, so copy the Line rows into it
        Rec.DeleteAll();
        Source.Reset();
        Source.SetRange(Kind, Source.Kind::Line);
        if Source.FindSet() then
            repeat
                Rec := Source;
                Rec.Insert();
            until Source.Next() = 0;
        if Rec.FindFirst() then;
    end;
}
