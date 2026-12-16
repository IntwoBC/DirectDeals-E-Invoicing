pageextension 50102 "I2I Sales Order" extends "Sales Order"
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
                    ToolTip = 'Validate this sales order for e-invoice requirements before posting.';
                    Image = Invoice;

                    trigger OnAction()
                    var
                        Validator: Codeunit "I2I E-Invoice Validator";
                        Errors: List of [Text];
                    begin
                        if not Validator.ValidateSalesOrder(Rec, Errors) then begin
                            Message('The sales order has e-invoice validation errors:\%1', Validator.FormatValidationErrors(Errors));
                            exit;
                        end;

                        Message('The sales order passed e-invoice validation and is ready for posting.');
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
