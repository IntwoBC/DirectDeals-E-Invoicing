codeunit 50110 "I2I E-Invoice Post Validator"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD;
    [EventSubscriber(ObjectType::Page, Page::"Posted Sales Inv. - Update", OnAfterRecordChanged, '', false, false)]
    local procedure OnAfterRecordChanged(var SalesInvoiceHeader: Record "Sales Invoice Header"; xSalesInvoiceHeader: Record "Sales Invoice Header"; var IsChanged: Boolean)
    begin
        if xSalesInvoiceHeader."I2I Send to FTA" = SalesInvoiceHeader."I2I Send to FTA" then
            exit;

        if not Confirm('Do you want to update the Send to FTA setting?', false) then begin
            SalesInvoiceHeader."I2I Send to FTA" := xSalesInvoiceHeader."I2I Send to FTA";
            exit;
        end;

        IsChanged := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales Inv. Header - Edit", 'OnRunOnBeforeAssignValues', '', false, false)]
    local procedure UpdateEInvoiceFieldsOnPostedInvoice(var SalesInvoiceHeader: Record "Sales Invoice Header"; SalesInvoiceHeaderRec: Record "Sales Invoice Header")
    begin
        if SalesInvoiceHeader."I2I Send to FTA" = SalesInvoiceHeaderRec."I2I Send to FTA" then
            exit;

        SalesInvoiceHeader."I2I Send to FTA" := SalesInvoiceHeaderRec."I2I Send to FTA";
        if SalesInvoiceHeader."I2I Send to FTA" then
            SalesInvoiceHeader."I2I E-Invoice Status" := SalesInvoiceHeader."I2I E-Invoice Status"::Open
        else
            Clear(SalesInvoiceHeader."I2I E-Invoice Status");
    end;

    // Posted Sales Cr. Memo - Update: tell the page that Send to FTA changed, so it saves
    [EventSubscriber(ObjectType::Page, Page::"Pstd. Sales Cr. Memo - Update", OnAfterRecordChanged, '', false, false)]
    local procedure OnAfterCrMemoRecordChanged(var SalesCrMemoHeader: Record "Sales Cr.Memo Header"; xSalesCrMemoHeader: Record "Sales Cr.Memo Header"; var IsChanged: Boolean)
    begin
        if xSalesCrMemoHeader."I2I Invoice Reference" <> SalesCrMemoHeader."I2I Invoice Reference" then
            IsChanged := true;

        if xSalesCrMemoHeader."I2I Send to FTA" = SalesCrMemoHeader."I2I Send to FTA" then
            exit;

        if not Confirm('Do you want to update the Send to FTA setting?', false) then begin
            SalesCrMemoHeader."I2I Send to FTA" := xSalesCrMemoHeader."I2I Send to FTA";
            exit;
        end;

        IsChanged := true;
    end;

    // copies Send to FTA onto the posted credit memo and sets the E-Invoice Status to match
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales Credit Memo Hdr. - Edit", 'OnBeforeSalesCrMemoHeaderModify', '', false, false)]
    local procedure UpdateEInvoiceFieldsOnPostedCrMemo(var SalesCrMemoHeader: Record "Sales Cr.Memo Header"; FromSalesCrMemoHeader: Record "Sales Cr.Memo Header")
    begin
        SalesCrMemoHeader."I2I Invoice Reference" := FromSalesCrMemoHeader."I2I Invoice Reference";

        if SalesCrMemoHeader."I2I Send to FTA" = FromSalesCrMemoHeader."I2I Send to FTA" then
            exit;

        SalesCrMemoHeader."I2I Send to FTA" := FromSalesCrMemoHeader."I2I Send to FTA";
        if SalesCrMemoHeader."I2I Send to FTA" then
            SalesCrMemoHeader."I2I E-Invoice Status" := SalesCrMemoHeader."I2I E-Invoice Status"::Open
        else
            Clear(SalesCrMemoHeader."I2I E-Invoice Status");
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales-Post", 'OnAfterPostSalesDoc', '', false, false)]
    local procedure SetEInvoiceStatusOpenAfterPosting(var SalesHeader: Record "Sales Header"; var GenJnlPostLine: Codeunit "Gen. Jnl.-Post Line"; SalesShptHdrNo: Code[20]; RetRcpHdrNo: Code[20]; SalesInvHdrNo: Code[20]; SalesCrMemoHdrNo: Code[20]; CommitIsSuppressed: Boolean; InvtPickPutaway: Boolean; var CustLedgerEntry: Record "Cust. Ledger Entry"; WhseShip: Boolean; WhseReceiv: Boolean; PreviewMode: Boolean)
    var
        Setup: Record "I2I E-Invoice Setup";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
        InvoiceReference: Codeunit "I2I E-Inv. Invoice Reference";
        PostedInvoiceNotFoundErr: Label 'Posted sales invoice %1 could not be found after posting.';
        PostedCrMemoNotFoundErr: Label 'Posted sales credit memo %1 could not be found after posting.';
    begin
        if PreviewMode then
            exit;

        if SalesInvHdrNo <> '' then begin
            if not SalesInvoiceHeader.Get(SalesInvHdrNo) then
                Error(PostedInvoiceNotFoundErr, SalesInvHdrNo);
            // Send to FTA = posted number starts with the prefix from setup (e.g. PSI)
            SalesInvoiceHeader."I2I Send to FTA" := Setup.IsFTAInvoiceNo(SalesInvoiceHeader."No.");
            // only FTA documents from the go-live date (or testing period) on are queued for the job queue
            if SalesInvoiceHeader."I2I Send to FTA" and Setup.IsEInvoicingActive(SalesInvoiceHeader."Posting Date") then
                SalesInvoiceHeader."I2I E-Invoice Status" := SalesInvoiceHeader."I2I E-Invoice Status"::Open;
            SalesInvoiceHeader.Modify();
        end;

        if SalesCrMemoHdrNo <> '' then begin
            if not SalesCrMemoHeader.Get(SalesCrMemoHdrNo) then
                Error(PostedCrMemoNotFoundErr, SalesCrMemoHdrNo);
            SalesCrMemoHeader."I2I Send to FTA" := Setup.IsFTACrMemoNo(SalesCrMemoHeader."No.");
            if SalesCrMemoHeader."I2I Send to FTA" and Setup.IsEInvoicingActive(SalesCrMemoHeader."Posting Date") then
                SalesCrMemoHeader."I2I E-Invoice Status" := SalesCrMemoHeader."I2I E-Invoice Status"::Open;
            // no Applies-to Doc. No.: take the original PSI invoice from the Sales Order Staging
            if SalesCrMemoHeader."I2I Send to FTA" and (SalesCrMemoHeader."Applies-to Doc. No." = '') and (SalesCrMemoHeader."I2I Invoice Reference" = '') then
                SalesCrMemoHeader."I2I Invoice Reference" := InvoiceReference.FindInvoiceNoInStaging(InvoiceReference.GetSOMSOrderNo(SalesCrMemoHeader));
            SalesCrMemoHeader.Modify();
        end;
    end;
}
