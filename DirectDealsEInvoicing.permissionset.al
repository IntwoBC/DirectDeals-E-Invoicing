namespace UAE;

using Microsoft.Sales.History;

permissionset 50100 "Direct Deals E-Inv."
{
    Assignable = true;
    Permissions = tabledata "I2I E-Invoice Log Entry"=RIMD,
        tabledata "I2I E-Invoice Setup"=RIMD,
        tabledata "I2I E-Invoice Cue"=RIMD,
        tabledata "Sales Invoice Header"=RIMD,
        tabledata "Sales Cr.Memo Header"=RIMD,
        table "I2I E-Invoice Log Entry"=X,
        table "I2I E-Inv. Preview Header"=X,
        table "I2I E-Inv. Preview Line"=X,
        table "I2I E-Invoice Setup"=X,
        table "I2I E-Invoice Cue"=X,
        codeunit "I2I E-Inv. JSON Builder"=X,
        codeunit "I2I E-Inv. Invoice Reference"=X,
        codeunit "I2I E-Inv. JSON Export"=X,
        codeunit "I2I E-Inv. Preview Mgt."=X,
        codeunit "I2I E-Invoice API Client"=X,
        codeunit "I2I E-Invoice Doc. Processor"=X,
        codeunit "I2I E-Invoice Job Queue Create"=X,
        codeunit "I2I E-Invoice Job Queue Runner"=X,
        codeunit "I2I E-Invoice Log Mgt."=X,
        codeunit "I2I E-Invoice Post Validator"=X,
        codeunit "I2I E-Invoice Report Job"=X,
        codeunit "I2I E-Invoice Sender"=X,
        codeunit "I2I E-Invoice Validator"=X,
        page "I2I E-Invoice Log Entires"=X,
        page "I2I E-Invoice Payload Viewer"=X,
        page "I2I E-Invoice Setup"=X,
        page "I2I E-Invoice Preview"=X,
        page "I2I E-Inv. Preview Lines"=X,
        page "I2I E-Inv. Preview Tax"=X,
        page "I2I E-Invoice Activities"=X,
        page "I2I E-Invoice Status Chart"=X;
}