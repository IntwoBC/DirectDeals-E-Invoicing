pageextension 50103 "I2I Sales Invoice" extends "Sales Invoice"
{
    actions
    {
        addlast(Processing)
        {
            group("I2I E-Invoicing")
            {
                Caption = 'E-Invoicing';
                Image = Check;

                action("I2I Validate E-Invoice")
                {
                    ApplicationArea = All;
                    Caption = 'Validate E-Invoice';
                    ToolTip = 'Validate this sales invoice for e-invoice requirements before posting.';
                    Image = Invoice;

                    trigger OnAction()
                    var
                        Validator: Codeunit "I2I E-Invoice Validator";
                        Errors: List of [Text];
                    begin
                        if not Validator.ValidateSalesInvoice(Rec, Errors) then begin
                            Message('The sales invoice has e-invoice validation errors:\%1', Validator.FormatValidationErrors(Errors));
                            exit;
                        end;

                        Message('The sales invoice passed e-invoice validation and is ready for posting.');
                    end;
                }
            }
        }
        // show Validate E-Invoice on the Home tab of the action bar
        addlast(Category_Process)
        {
            actionref("I2I Validate E-Invoice_Promoted"; "I2I Validate E-Invoice") { }
        }
    }
}
