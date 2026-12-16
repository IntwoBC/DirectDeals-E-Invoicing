namespace DirectDealsEInvoicing.DirectDealsEInvoicing;

using Microsoft.Sales.History;

pageextension 50104 "I2I Posted Sales Inv. - Update" extends "Posted Sales Inv. - Update"
{
    layout
    {
        addafter("Invoice Details")
        {
            group("E-Invoicing")
            {
                field("Send to FTA"; Rec."I2I Send to FTA")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the result of the tax authority (FTA): Submitted, Acknowledged, Accepted or Rejected.';
                }
            }
        }
    }
}