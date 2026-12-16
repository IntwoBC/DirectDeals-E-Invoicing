pageextension 50108 "I2I Pstd. Sales Cr.Memo - Upd" extends "Pstd. Sales Cr. Memo - Update"
{
    layout
    {
        addafter("Cr. Memo Details")
        {
            group("E-Invoicing")
            {
                Caption = 'E-Invoicing';

                field("Send to FTA"; Rec."I2I Send to FTA")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether this posted credit memo is sent to the FTA through e-invoicing. Turning it on sets the E-Invoice Status to Open so the job queue sends it; turning it off clears the status.';
                }
                field("Invoice Reference"; Rec."I2I Invoice Reference")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the original posted sales invoice sent as the preceding invoice to the FTA when Applies-to Doc. No. is blank. Filled at posting from the Sales Order Staging; fill it here when it could not be found.';
                }
            }
        }
    }
}
