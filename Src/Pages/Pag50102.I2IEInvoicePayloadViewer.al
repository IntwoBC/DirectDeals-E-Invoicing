page 50102 "I2I E-Invoice Payload Viewer"
{
    ApplicationArea = All;
    Caption = 'E-Invoice Payload';
    PageType = Card;
    UsageCategory = None;
    Editable = false;

    layout
    {
        area(Content)
        {
            group(PayloadGroup)
            {
                ShowCaption = false;

                field(Payload; DisplayText)
                {
                    ShowCaption = false;
                    MultiLine = true;
                    ToolTip = 'Shows the selected payload or message. Select the text to copy it.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action("I2I Show Formatted")
            {
                Caption = 'Show Formatted';
                Image = ShowList;
                Enabled = CanShowFormatted;
                ToolTip = 'Show the JSON with line breaks and indentation.';

                trigger OnAction()
                begin
                    ShowingFormatted := true;
                    UpdateView();
                end;
            }
            action("I2I Show Raw")
            {
                Caption = 'Show Raw';
                Image = Text;
                Enabled = CanShowRaw;
                ToolTip = 'Show the text exactly as it was stored.';

                trigger OnAction()
                begin
                    ShowingFormatted := false;
                    UpdateView();
                end;
            }
            action("I2I Download")
            {
                Caption = 'Download';
                Image = Export;
                Enabled = CanDownload;
                ToolTip = 'Download the payload as a file, for example to send it to Infinite.';

                trigger OnAction()
                begin
                    DownloadPayload();
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Process';

                actionref(ShowFormatted_Promoted; "I2I Show Formatted") { }
                actionref(ShowRaw_Promoted; "I2I Show Raw") { }
                actionref(Download_Promoted; "I2I Download") { }
            }
        }
    }

    var
        PageTitle: Text;
        RawText: Text;
        FormattedText: Text;
        DisplayText: Text;
        FileName: Text;
        IsJson: Boolean;
        ShowingFormatted: Boolean;
        CanShowFormatted: Boolean;
        CanShowRaw: Boolean;
        CanDownload: Boolean;

    trigger OnOpenPage()
    begin
        if PageTitle <> '' then
            CurrPage.Caption := PageTitle;
    end;

    procedure SetContent(Title: Text; Content: Text; NewFileName: Text)
    var
        Token: JsonToken;
    begin
        PageTitle := Title;
        RawText := Content;
        FileName := NewFileName;
        IsJson := Token.ReadFrom(Content);
        if IsJson then
            FormattedText := FormatJson(Content);
        ShowingFormatted := IsJson;
        UpdateView();
    end;

    procedure SetPayload(NewPayload: Text)
    begin
        // kept for existing callers
        SetContent('', NewPayload, '');
    end;

    local procedure UpdateView()
    begin
        if ShowingFormatted then
            DisplayText := FormattedText
        else
            DisplayText := RawText;
        CanShowFormatted := IsJson and not ShowingFormatted;
        CanShowRaw := IsJson and ShowingFormatted;
        CanDownload := (FileName <> '') and (RawText <> '');
    end;

    local procedure DownloadPayload()
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        OutStr: OutStream;
        DownloadName: Text;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(RawText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        DownloadName := FileName;
        DownloadFromStream(InStr, '', '', '', DownloadName);
    end;

    local procedure FormatJson(Json: Text): Text
    var
        Builder: TextBuilder;
        Character: Char;
        LineFeed: Char;
        NewLine: Text;
        Position: Integer;
        Indent: Integer;
        InString: Boolean;
        Escaped: Boolean;
    begin
        // AL has no pretty-print, so walk the text and add breaks outside of string values
        LineFeed := 10;
        NewLine := Format(LineFeed);
        for Position := 1 to StrLen(Json) do begin
            Character := Json[Position];
            if InString then begin
                Builder.Append(Format(Character));
                if Escaped then
                    Escaped := false
                else
                    if Character = '\' then
                        Escaped := true
                    else
                        if Character = '"' then
                            InString := false;
            end else
                case Character of
                    '"':
                        begin
                            InString := true;
                            Builder.Append(Format(Character));
                        end;
                    '{', '[':
                        begin
                            Indent += 1;
                            Builder.Append(Format(Character) + NewLine + PadStr('', Indent * 2));
                        end;
                    '}', ']':
                        begin
                            Indent -= 1;
                            Builder.Append(NewLine + PadStr('', Indent * 2) + Format(Character));
                        end;
                    ',':
                        Builder.Append(',' + NewLine + PadStr('', Indent * 2));
                    ':':
                        Builder.Append(': ');
                    9, 10, 13, 32:
                        ; // whitespace between tokens is rebuilt above
                    else
                        Builder.Append(Format(Character));
                end;
        end;
        exit(Builder.ToText());
    end;
}
