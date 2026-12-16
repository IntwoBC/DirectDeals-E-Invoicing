codeunit 50112 "I2I E-Inv. Invoice Reference"
{
    Permissions = tabledata "Sales Cr.Memo Header" = rm;

    // Finds the original invoice (PrecedingInvoiceReference) of a posted sales credit memo:
    //  1. Applies-to Doc. No. on the credit memo
    //  2. Invoice Reference on the credit memo (filled at posting, or by the user on Update Document)
    //  3. Sales Order Staging (table 50020, other extension): the last entry with
    //     OrderNo = the credit memo's SOMS Order No., Posted BC Document No. starting with PSI and
    //     statusId = 23 (normal orders), or statusId blank/0 with Sales Order Type = Virtual SO.
    // The staging table and the SOMS Order No. field belong to another extension. They are read
    // with RecordRef by number/name, so this app has no dependency on that extension; if they are
    // not installed, the lookup simply finds nothing.

    procedure GetPrecedingInvoiceNo(SalesCrMemoHeader: Record "Sales Cr.Memo Header"): Code[20]
    begin
        if SalesCrMemoHeader."Applies-to Doc. No." <> '' then
            exit(SalesCrMemoHeader."Applies-to Doc. No.");
        if SalesCrMemoHeader."I2I Invoice Reference" <> '' then
            exit(SalesCrMemoHeader."I2I Invoice Reference");
        exit(FindInvoiceNoInStaging(GetSOMSOrderNo(SalesCrMemoHeader)));
    end;

    // fills Invoice Reference from the Sales Order Staging; true when an invoice was found
    procedure FillInvoiceReference(var SalesCrMemoHeader: Record "Sales Cr.Memo Header"): Boolean
    var
        InvoiceNo: Code[20];
    begin
        InvoiceNo := FindInvoiceNoInStaging(GetSOMSOrderNo(SalesCrMemoHeader));
        if InvoiceNo = '' then
            exit(false);
        SalesCrMemoHeader."I2I Invoice Reference" := InvoiceNo;
        SalesCrMemoHeader.Modify();
        exit(true);
    end;

    // SOMS Order No. field on Sales Cr.Memo Header, added by the other extension
    procedure GetSOMSOrderNo(SalesCrMemoHeader: Record "Sales Cr.Memo Header"): Code[50]
    var
        FieldRec: Record Field;
        RecRef: RecordRef;
        SOMSOrderNo: Text;
    begin
        FieldRec.SetRange(TableNo, Database::"Sales Cr.Memo Header");
        FieldRec.SetRange(FieldName, SOMSOrderNoFieldNameTok);
        if not FieldRec.FindFirst() then
            exit('');
        RecRef.GetTable(SalesCrMemoHeader);
        SOMSOrderNo := Format(RecRef.Field(FieldRec."No.").Value);
        RecRef.Close();
        exit(CopyStr(DelChr(SOMSOrderNo, '<>', ' '), 1, 50));
    end;

    // last staging entry (highest Entry No.) for this SOMS order with a PSI invoice:
    // normal orders have statusId 23; Virtual SO orders have statusId blank or 0
    procedure FindInvoiceNoInStaging(SOMSOrderNo: Code[50]): Code[20]
    var
        AllObj: Record AllObj;
        RecRef: RecordRef;
        PostedDocNo: Text;
    begin
        if SOMSOrderNo = '' then
            exit('');
        if not AllObj.Get(AllObj."Object Type"::Table, StagingTableNo()) then
            exit('');

        RecRef.Open(StagingTableNo());
        if not (RecRef.FieldExist(StagingOrderNoFieldNo()) and RecRef.FieldExist(StagingStatusIdFieldNo()) and
                RecRef.FieldExist(StagingPostedDocNoFieldNo())) then begin
            RecRef.Close();
            exit('');
        end;
        RecRef.Field(StagingOrderNoFieldNo()).SetRange(SOMSOrderNo);
        RecRef.Field(StagingPostedDocNoFieldNo()).SetFilter(InvoicePrefixFilterTok);

        // 1. normal sales order: statusId 23
        RecRef.Field(StagingStatusIdFieldNo()).SetRange(StagingInvoicedStatusTok);
        if RecRef.FindLast() then
            PostedDocNo := Format(RecRef.Field(StagingPostedDocNoFieldNo()).Value)
        else
            // 2. Virtual SO: statusId blank or 0
            if RecRef.FieldExist(StagingSalesOrderTypeFieldNo()) then begin
                RecRef.Field(StagingStatusIdFieldNo()).SetFilter('%1|%2', '', StagingVirtualStatusTok);
                if RecRef.FindSet() then
                    repeat
                        // Sales Order Type is an enum of the other extension, so it is compared by its name
                        if Format(RecRef.Field(StagingSalesOrderTypeFieldNo()).Value) = VirtualSOTypeTok then
                            PostedDocNo := Format(RecRef.Field(StagingPostedDocNoFieldNo()).Value);
                    until RecRef.Next() = 0;
            end;
        RecRef.Close();
        exit(CopyStr(PostedDocNo, 1, 20));
    end;

    local procedure StagingTableNo(): Integer
    begin
        exit(50020); // "Sales Order Staging"
    end;

    local procedure StagingOrderNoFieldNo(): Integer
    begin
        exit(4); // OrderNo = SOMS Order No.
    end;

    local procedure StagingStatusIdFieldNo(): Integer
    begin
        exit(60); // statusId
    end;

    local procedure StagingPostedDocNoFieldNo(): Integer
    begin
        exit(74); // "Posted BC Document No."
    end;

    local procedure StagingSalesOrderTypeFieldNo(): Integer
    begin
        exit(90); // "Sales Order Type" (Virtual SO)
    end;

    var
        SOMSOrderNoFieldNameTok: Label 'SOMS Order No.', Locked = true;
        StagingInvoicedStatusTok: Label '23', Locked = true;
        StagingVirtualStatusTok: Label '0', Locked = true;
        VirtualSOTypeTok: Label 'Virtual SO', Locked = true;
        InvoicePrefixFilterTok: Label 'PSI*', Locked = true;
}
