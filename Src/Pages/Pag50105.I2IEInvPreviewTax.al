page 50105 "I2I E-Inv. Preview Tax"
{
    ApplicationArea = All;
    Caption = 'Tax Summary';
    PageType = ListPart;
    SourceTable = "I2I E-Inv. Preview Line";
    SourceTableView = where(Kind = const(Tax));
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(TaxLines)
            {
                field("Tax Category"; Rec."Tax Category") { Caption = 'Tax Category (TaxCategoryCoded)'; StyleExpr = ErrorStyle; ToolTip = 'Source Field: VAT Posting Setup."Tax Category" (matched by VAT Identifier and VAT %) | JSON: InvoiceSummary.TaxSummary.Tax[].TaxCategoryCoded | Data Type: string (S or Z)'; }
                field("Tax Percent"; Rec."Tax Percent") { Caption = 'Tax % (TaxPercent)'; ToolTip = 'Source Field: VAT Amount Line."VAT %" (calculated by BC from the lines) | JSON: InvoiceSummary.TaxSummary.Tax[].TaxPercent | Data Type: number'; }
                field("Taxable Amount"; Rec."Taxable Amount") { Caption = 'Taxable Amount (TaxableAmount)'; ToolTip = 'Source Field: VAT Amount Line."VAT Base" | JSON: InvoiceSummary.TaxSummary.Tax[].TaxableAmount | Data Type: number'; }
                field("Tax Amount"; Rec."Tax Amount") { Caption = 'Tax Amount (TaxAmount)'; ToolTip = 'Source Field: VAT Amount Line."VAT Amount" | JSON: InvoiceSummary.TaxSummary.Tax[].TaxAmount | Data Type: number'; }
                field("Tax Currency"; Rec."Tax Currency") { Caption = 'Currency (TaxCurrencyCoded)'; ToolTip = 'Source Field: Currency."ISO Code" of the document currency, else General Ledger Setup."LCY Code" | JSON: InvoiceSummary.TaxSummary.Tax[].TaxCurrencyCoded | Data Type: string'; }
                field("Exemption Code"; Rec."Exemption Code") { Caption = 'Exemption Code (TaxExemptionReasonCode)'; ToolTip = 'Source Field: VAT Clause.Code | JSON: InvoiceSummary.TaxSummary.Tax[].TaxExemptionReasonCode | Data Type: string'; }
                field("Exemption Reason"; Rec."Exemption Reason") { Caption = 'Exemption Reason (TaxExemptionReason)'; ToolTip = 'Source Field: VAT Clause.Description | JSON: InvoiceSummary.TaxSummary.Tax[].TaxExemptionReason | Data Type: string'; }
                field(Errors; Rec.Errors) { StyleExpr = ErrorStyle; ToolTip = 'Specifies problems found in this tax row, such as an empty tax category.'; }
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
        Rec.DeleteAll();
        Source.Reset();
        Source.SetRange(Kind, Source.Kind::Tax);
        if Source.FindSet() then
            repeat
                Rec := Source;
                Rec.Insert();
            until Source.Next() = 0;
        if Rec.FindFirst() then;
    end;
}
