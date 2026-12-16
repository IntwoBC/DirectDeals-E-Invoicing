table 50104 "I2I E-Invoice Cue"
{
    // One record, used only for the E-Invoice tiles on the role center.
    // Each tile counts posted documents with one E-Invoice Status.
    Caption = 'E-Invoice Cue';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
        }
        field(10; "Invoices Pending"; Integer)
        {
            Caption = 'Pending';
            FieldClass = FlowField;
            CalcFormula = count("Sales Invoice Header" where("I2I E-Invoice Status" = const(Open)));
            Editable = false;
        }
        field(11; "Invoices In Progress"; Integer)
        {
            Caption = 'In Progress';
            FieldClass = FlowField;
            CalcFormula = count("Sales Invoice Header" where("I2I E-Invoice Status" = const("In Progress")));
            Editable = false;
        }
        field(12; "Invoices Processed"; Integer)
        {
            Caption = 'Processed';
            FieldClass = FlowField;
            CalcFormula = count("Sales Invoice Header" where("I2I E-Invoice Status" = const(Processed)));
            Editable = false;
        }
        field(13; "Invoices Failed"; Integer)
        {
            Caption = 'Failed';
            FieldClass = FlowField;
            CalcFormula = count("Sales Invoice Header" where("I2I E-Invoice Status" = const(Failed)));
            Editable = false;
        }
        field(14; "Invoices Error"; Integer)
        {
            Caption = 'Error';
            FieldClass = FlowField;
            CalcFormula = count("Sales Invoice Header" where("I2I E-Invoice Status" = const(Error)));
            Editable = false;
        }
        field(20; "Cr. Memos Pending"; Integer)
        {
            Caption = 'Pending';
            FieldClass = FlowField;
            CalcFormula = count("Sales Cr.Memo Header" where("I2I E-Invoice Status" = const(Open)));
            Editable = false;
        }
        field(21; "Cr. Memos In Progress"; Integer)
        {
            Caption = 'In Progress';
            FieldClass = FlowField;
            CalcFormula = count("Sales Cr.Memo Header" where("I2I E-Invoice Status" = const("In Progress")));
            Editable = false;
        }
        field(22; "Cr. Memos Processed"; Integer)
        {
            Caption = 'Processed';
            FieldClass = FlowField;
            CalcFormula = count("Sales Cr.Memo Header" where("I2I E-Invoice Status" = const(Processed)));
            Editable = false;
        }
        field(23; "Cr. Memos Failed"; Integer)
        {
            Caption = 'Failed';
            FieldClass = FlowField;
            CalcFormula = count("Sales Cr.Memo Header" where("I2I E-Invoice Status" = const(Failed)));
            Editable = false;
        }
        field(24; "Cr. Memos Error"; Integer)
        {
            Caption = 'Error';
            FieldClass = FlowField;
            CalcFormula = count("Sales Cr.Memo Header" where("I2I E-Invoice Status" = const(Error)));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}
