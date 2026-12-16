table 50100 "I2I E-Invoice Setup"
{
    Caption = 'E-Invoice Setup';
    DataClassification = ToBeClassified;

    fields
    {
        field(1; "I2I Primary Key"; Code[20])
        {
            Caption = 'Primary Key';
            DataClassification = ToBeClassified;
        }
        field(2; "I2I Environment"; Enum "I2I E-Invoice Environment")
        {
            Caption = 'Environment';
            trigger OnValidate()
            begin
                "I2I Token Expires At" := 0DT;
                // the testing period must never apply in production
                if "I2I Environment" = "I2I Environment"::PROD then
                    "I2I Test Start Date" := 0D;
            end;
        }
        field(3; "I2I Base URL"; Text[250])
        {
            Caption = 'Base URL';
            trigger OnValidate()
            begin
                "I2I Base URL" := DelChr("I2I Base URL", '>', '/');
            end;
        }
        field(4; "I2I Client ID"; Text[100])
        {
            Caption = 'Client ID';
        }
        // field(5; "I2I Client Secret"; Text[250])
        // {
        //     Caption = 'Client Secret';
        // }
        field(5; "I2I Token Expires At"; DateTime)
        {
            Caption = 'Token Expires At';
        }
        field(6; "I2I Max Technical Retries"; Integer)
        {
            InitValue = 3;
            Caption = 'Max Technical Retries';
        }
        field(7; "I2I Go-Live Date"; Date)
        {
            Caption = 'Go-Live Date';
            // documents with a posting date before this date are never e-invoiced; blank = not live yet
            trigger OnValidate()
            begin
                CheckTestingPeriod();
            end;
        }
        field(9; "I2I Token Path"; Text[250])
        {
            Caption = 'Token Path';
            InitValue = '/oauth2/token';
        }
        field(10; "I2I Submit Path"; Text[250])
        {
            Caption = 'Submit Path';
            InitValue = '/api/base/documents';
        }
        field(11; "I2I Report Poll Path"; Text[250])
        {
            Caption = 'Report Poll Path';
            InitValue = '/api/base/events-queue/documents/content';
        }
        field(12; "I2I Acknowledge Path"; Text[250])
        {
            Caption = 'Acknowledge Path';
            InitValue = '/api/base/events-queue/documents/';
        }
        field(13; "I2I API Version"; Text[10])
        {
            Caption = 'API Version (X-EDI-Version)';
            InitValue = 'v1';
        }
        field(14; "I2I Submit Document Type"; Text[50])
        {
            Caption = 'Submit Document Type';
            InitValue = 'IN_UAE_INVOICE';
        }
        field(15; "I2I Report Document Type"; Text[50])
        {
            Caption = 'Report Document Type';
            InitValue = 'OUT_UAE_REPORTS';
        }
        field(16; "I2I Request Timeout (sec.)"; Integer)
        {
            Caption = 'Request Timeout (sec.)';
            InitValue = 60;
            MinValue = 5;
        }
        field(17; "I2I Max Documents per Run"; Integer)
        {
            Caption = 'Max Documents per Run';
            InitValue = 50;
            MinValue = 1;
        }
        field(18; "I2I Max Reports per Run"; Integer)
        {
            Caption = 'Max Reports per Run';
            InitValue = 50;
            MinValue = 1;
        }
        field(19; "I2I Def. Credit Reason Code"; Text[20])
        {
            Caption = 'Default Credit Note Reason Code';
            InitValue = 'DL8.61.1.E';
        }
        field(20; "I2I Queue Metadata Path"; Text[250])
        {
            Caption = 'Queue Metadata Path';
            InitValue = '/api/base/events-queue/documents';
        }
        field(21; "I2I Document Content Path"; Text[250])
        {
            Caption = 'Document Content Path';
            InitValue = '/api/base/documents/%1/content';
        }
        field(22; "I2I Transmission Channel ID"; Text[100])
        {
            Caption = 'Transmission Channel ID';
        }
        field(23; "I2I VAT Clause for AE(VAT 0)"; Code[20])
        {
            Caption = 'VAT Clause for AE(VAT 0)';
            TableRelation = "VAT Clause".Code;
        }
        field(27; "I2I VAT Clause Export(VAT 0)"; Code[20])
        {
            Caption = 'VAT Clause for Export(VAT 0)';
            TableRelation = "VAT Clause".Code;
        }
        // TESTING PERIOD: to stop testing, clear this date. To remove the feature, delete this field,
        // the testing lines in IsEInvoicingActive and CheckTestingPeriod.
        field(24; "I2I Test Start Date"; Date)
        {
            Caption = 'Test Start Date';
            trigger OnValidate()
            begin
                CheckTestingPeriod();
            end;
        }
        // only posted documents that use these number series are sent to FTA
        // G/L Account lines with this account are sent as goods when Description 2 holds an item number
        field(8; "I2I Sales Product G/L"; Code[20])
        {
            Caption = 'Sales Product G/L';
            TableRelation = "G/L Account"."No.";
            DataClassification = ToBeClassified;
        }

    }
    keys
    {
        key(PK; "I2I Primary Key")
        {
            Clustered = true;
        }
    }


    // true when a posted sales invoice with this number must be sent to FTA
    procedure IsFTAInvoiceNo(DocumentNo: Code[20]): Boolean
    begin
        exit(HasPrefix(DocumentNo, FTAInvoicePrefixTok));
    end;

    // true when a posted sales credit memo with this number must be sent to FTA
    procedure IsFTACrMemoNo(DocumentNo: Code[20]): Boolean
    begin
        exit(HasPrefix(DocumentNo, FTACrMemoPrefixTok));
    end;

    // e.g. PSI0031450 starts with PSI
    local procedure HasPrefix(DocumentNo: Code[20]; Prefix: Code[20]): Boolean
    begin
        exit(CopyStr(DocumentNo, 1, StrLen(Prefix)) = Prefix);
    end;

    procedure IsEInvoicingActive(PostingDate: Date): Boolean
    begin
        if not Get() then
            exit(false);

        if "I2I Environment" = "I2I Environment"::PROD then
            exit(IsProdActive(PostingDate));

        exit(IsTestWindowActive());
    end;

    local procedure IsProdActive(PostingDate: Date): Boolean
    begin
        if "I2I Go-Live Date" = 0D then
            exit(false);

        exit(PostingDate >= "I2I Go-Live Date");
    end;

    local procedure IsTestWindowActive(): Boolean
    begin
        // UAT/STAGE: posting date is irrelevant, only today's date matters
        if "I2I Test Start Date" = 0D then
            exit(false);

        if Today() < "I2I Test Start Date" then
            exit(false);

        // No Go-Live date set = open-ended testing window
        if "I2I Go-Live Date" = 0D then
            exit(true);

        exit(Today() <= "I2I Go-Live Date");
    end;

    local procedure CheckTestingPeriod()
    var
        TestingInProdErr: Label 'A testing period cannot be used when the environment is PROD. Clear the Test Start Date.';
        TestAfterGoLiveErr: Label 'The Test Start Date (%1) must be before the Go-Live Date (%2).', Comment = '%1 = test start date, %2 = go-live date';
    begin
        if "I2I Test Start Date" = 0D then
            exit;
        if "I2I Environment" = "I2I Environment"::PROD then
            Error(TestingInProdErr);
        if ("I2I Go-Live Date" <> 0D) and ("I2I Test Start Date" >= "I2I Go-Live Date") then
            Error(TestAfterGoLiveErr, "I2I Test Start Date", "I2I Go-Live Date");
    end;

    procedure SetClientSecret(NewSecret: Text)
    begin
        if NewSecret = '' then begin
            if IsolatedStorage.Contains(SecretKey(), DataScope::Company) then
                IsolatedStorage.Delete(SecretKey(), DataScope::Company);
            exit;
        end;
        IsolatedStorage.Set(SecretKey(), NewSecret, DataScope::Company);
    end;

    procedure HasClientSecret(): Boolean
    begin
        exit(IsolatedStorage.Contains(SecretKey(), DataScope::Company));
    end;

    procedure GetClientSecret(): Text
    var
        Value: Text;
    begin
        if not IsolatedStorage.Get(SecretKey(), DataScope::Company, Value) then
            Error(MissingSecretErr);
        exit(Value);
    end;

    local procedure SecretKey(): Text
    begin
        exit('I2IEInvClientSecret-' + Format("I2I Environment"));
    end;

    var
        MissingSecretErr: Label 'The client secret is not set up for this environment.';

    procedure RestoreDefaults()
    begin
        "I2I Token Path" := '/oauth2/token';
        "I2I Submit Path" := '/api/base/documents';
        "I2I Report Poll Path" := '/api/base/events-queue/documents/content';
        "I2I Acknowledge Path" := '/api/base/events-queue/documents/';
        "I2I API Version" := 'v1';
        "I2I Submit Document Type" := 'IN_UAE_INVOICE';
        "I2I Report Document Type" := 'OUT_UAE_REPORTS';
        "I2I Request Timeout (sec.)" := 60;
        "I2I Max Documents per Run" := 50;
        "I2I Max Reports per Run" := 50;
        "I2I Def. Credit Reason Code" := 'DL8.61.1.E';
        "I2I Queue Metadata Path" := '/api/base/events-queue/documents';
        "I2I Document Content Path" := '/api/base/documents/%1/content';
    end;

    procedure ApplyMissingDefaults(): Boolean
    var
        DefaultsApplied: Boolean;
    begin
        if "I2I Token Path" = '' then begin
            "I2I Token Path" := '/oauth2/token';
            DefaultsApplied := true;
        end;
        if "I2I Submit Path" = '' then begin
            "I2I Submit Path" := '/api/base/documents';
            DefaultsApplied := true;
        end;
        if "I2I Report Poll Path" = '' then begin
            "I2I Report Poll Path" := '/api/base/events-queue/documents/content';
            DefaultsApplied := true;
        end;
        if "I2I Acknowledge Path" = '' then begin
            "I2I Acknowledge Path" := '/api/base/events-queue/documents/';
            DefaultsApplied := true;
        end;
        if "I2I API Version" = '' then begin
            "I2I API Version" := 'v1';
            DefaultsApplied := true;
        end;
        if "I2I Submit Document Type" = '' then begin
            "I2I Submit Document Type" := 'IN_UAE_INVOICE';
            DefaultsApplied := true;
        end;
        if "I2I Report Document Type" = '' then begin
            "I2I Report Document Type" := 'OUT_UAE_REPORTS';
            DefaultsApplied := true;
        end;
        if "I2I Request Timeout (sec.)" = 0 then begin
            "I2I Request Timeout (sec.)" := 60;
            DefaultsApplied := true;
        end;
        if "I2I Max Documents per Run" = 0 then begin
            "I2I Max Documents per Run" := 50;
            DefaultsApplied := true;
        end;
        if "I2I Max Reports per Run" = 0 then begin
            "I2I Max Reports per Run" := 50;
            DefaultsApplied := true;
        end;
        if "I2I Def. Credit Reason Code" = '' then begin
            "I2I Def. Credit Reason Code" := 'DL8.61.1.E';
            DefaultsApplied := true;
        end;
        if "I2I Queue Metadata Path" = '' then begin
            "I2I Queue Metadata Path" := '/api/base/events-queue/documents';
            DefaultsApplied := true;
        end;
        if "I2I Document Content Path" = '' then begin
            "I2I Document Content Path" := '/api/base/documents/%1/content';
            DefaultsApplied := true;
        end;
        exit(DefaultsApplied);
    end;

    procedure CheckConfigured()
    begin
        TestField("I2I Base URL");
        TestField("I2I Client ID");
        TestField("I2I Token Path");
        TestField("I2I Submit Path");
        TestField("I2I Report Poll Path");
        TestField("I2I Acknowledge Path");
        TestField("I2I API Version");
        TestField("I2I Submit Document Type");
        TestField("I2I Report Document Type");
    end;

    var
        // posted documents with these number prefixes are sent to FTA (agreed with FC)
        FTAInvoicePrefixTok: Label 'PSI', Locked = true;
        FTACrMemoPrefixTok: Label 'SR', Locked = true;
}
