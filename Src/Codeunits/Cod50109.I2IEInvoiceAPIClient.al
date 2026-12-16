codeunit 50109 "I2I E-Invoice API Client"
{
    Permissions = tabledata "Sales Invoice Header" = RIMD, tabledata "Sales Cr.Memo Header" = RIMD;

    local procedure GetAccessToken(ForceRefresh: Boolean): Text
    var
        Setup: Record "I2I E-Invoice Setup";
        TokenKey: Text;
        TokenValue: Text;
    begin
        GetSetup(Setup);

        if (Setup."I2I Token Expires At" <= (CurrentDateTime() + 60000)) or ForceRefresh then
            exit(RequestNewToken());

        TokenKey := 'I2IEInvToken-' + Format(Setup."I2I Environment");

        if IsolatedStorage.Get(TokenKey, DataScope::Company, TokenValue) then
            exit(TokenValue);

        exit(RequestNewToken());
    end;

    local procedure RequestNewToken(): Text
    var
        Setup: Record "I2I E-Invoice Setup";
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
        RequestContent: HttpContent;
        RequestHeaders: HttpHeaders;
        ContentHeaders: HttpHeaders;
        Base64Convert: Codeunit "Base64 Convert";
        ResponseText: Text;
        RequestBody: Text;
        ClientSecret: Text;
        EncodedCredentials: Text;
        TokenJson: JsonObject;
        Token: JsonToken;
        ExpiresIn: Integer;
        TokenValue: Text;
        TokenKey: Text;
    begin
        GetSetup(Setup);

        Client.Timeout := GetRequestTimeout(Setup);
        ClientSecret := Setup.GetClientSecret();

        EncodedCredentials := Base64Convert.ToBase64(Setup."I2I Client ID" + ':' + ClientSecret);

        RequestBody := 'grant_type=client_credentials';

        RequestContent.WriteFrom(RequestBody);
        RequestContent.GetHeaders(ContentHeaders);
        ContentHeaders.Clear();
        ContentHeaders.Add('Content-Type', 'application/x-www-form-urlencoded');

        Request.Method := 'POST';
        Request.SetRequestUri(Setup."I2I Base URL" + Setup."I2I Token Path");
        Request.Content := RequestContent;

        Request.GetHeaders(RequestHeaders);
        RequestHeaders.Add('Authorization', 'Basic ' + EncodedCredentials);

        if not Client.Send(Request, Response) then
            Error(TokenConnectionErr);

        Response.Content.ReadAs(ResponseText);

        if not Response.IsSuccessStatusCode() then
            Error(TokenRequestFailedErr, Response.HttpStatusCode(), ResponseText);

        if not TokenJson.ReadFrom(ResponseText) then
            Error(TokenInvalidJsonErr);

        if not TokenJson.Get('access_token', Token) then
            Error(TokenMissingAccessErr);

        TokenValue := Token.AsValue().AsText();

        if not TokenJson.Get('expires_in', Token) then
            Error(TokenMissingExpiresErr);

        ExpiresIn := Token.AsValue().AsInteger();

        TokenKey := 'I2IEInvToken-' + Format(Setup."I2I Environment");

        IsolatedStorage.Set(TokenKey, TokenValue, DataScope::Company);

        Setup."I2I Token Expires At" := CurrentDateTime() + (ExpiresIn * 1000);
        Setup.Modify();
        Commit();

        exit(TokenValue);
    end;

    // Setup page "Test Connection": always asks Infinite for a fresh token, so the
    // Client ID and Client Secret are really checked. Errors show Infinite's answer.
    procedure TestConnection()
    var
        Setup: Record "I2I E-Invoice Setup";
    begin
        GetSetup(Setup);
        if Setup."I2I Base URL" = '' then
            Error(TestMissingBaseUrlErr);
        if Setup."I2I Client ID" = '' then
            Error(TestMissingClientIdErr);
        if not Setup.HasClientSecret() then
            Error(TestMissingSecretErr);

        RequestNewToken();

        Setup.Get();
        Message(TestConnectionOkMsg, Setup."I2I Environment", Setup."I2I Token Expires At");
    end;

    procedure SendRequest(Method: Text; RelativePath: Text; RequestBody: Text; ExtraHeaders: Dictionary of [Text, Text]; var ResponseText: Text): Integer
    var
        Setup: Record "I2I E-Invoice Setup";
        TokenValue: Text;
        HTTPStatusCode: Integer;
    begin
        GetSetup(Setup);

        TokenValue := GetAccessToken(false);
        HTTPStatusCode := SendRequestWithToken(Setup."I2I Base URL" + RelativePath, Method, RequestBody, ExtraHeaders, TokenValue, ResponseText);
        if HTTPStatusCode = 401 then begin
            TokenValue := GetAccessToken(true);
            HTTPStatusCode := SendRequestWithToken(Setup."I2I Base URL" + RelativePath, Method, RequestBody, ExtraHeaders, TokenValue, ResponseText);
        end;
        exit(HTTPStatusCode);
    end;

    local procedure SendRequestWithToken(RequestUri: Text; Method: Text; RequestBody: Text; ExtraHeaders: Dictionary of [Text, Text]; TokenValue: Text; var ResponseText: Text): Integer
    var
        Setup: Record "I2I E-Invoice Setup";
        Client: HttpClient;
        HttpRequest: HttpRequestMessage;
        HttpResponse: HttpResponseMessage;
        RequestHeaders: HttpHeaders;
        HeaderKeys: List of [Text];
        HeaderKey: Text;
        HeaderValue: Text;
        RequestContent: HttpContent;
        ContentHeaders: HttpHeaders;
    begin
        GetSetup(Setup);
        Client.Timeout := GetRequestTimeout(Setup);
        HttpRequest.Method := Method;
        HttpRequest.SetRequestUri(RequestUri);
        HttpRequest.GetHeaders(RequestHeaders);
        RequestHeaders.Add('Authorization', 'Bearer ' + TokenValue);

        HeaderKeys := ExtraHeaders.Keys();
        foreach HeaderKey in HeaderKeys do begin
            ExtraHeaders.Get(HeaderKey, HeaderValue);
            RequestHeaders.Add(HeaderKey, HeaderValue);
        end;

        RequestContent.WriteFrom(RequestBody);
        RequestContent.GetHeaders(ContentHeaders);
        ContentHeaders.Clear();
        ContentHeaders.Add('Content-Type', 'application/json');
        HttpRequest.Content := RequestContent;

        if not Client.Send(HttpRequest, HttpResponse) then
            Error(ConnectionErr);

        HttpResponse.Content.ReadAs(ResponseText);
        exit(HttpResponse.HttpStatusCode());
    end;

    procedure GetNextReport(var ReportText: Text; var EventID: Text; var CorrelationID: Text): Integer
    var
        Setup: Record "I2I E-Invoice Setup";
        ExtraHeaders: Dictionary of [Text, Text];
        HTTPStatusCode: Integer;
    begin
        GetSetup(Setup);

        ExtraHeaders.Add('X-EDI-Version', Setup."I2I API Version");
        ExtraHeaders.Add('X-EDI-DocumentType', Setup."I2I Report Document Type");
        if Setup."I2I Transmission Channel ID" <> '' then
            ExtraHeaders.Add('X-EDI-ClientTransmissionChannelId', Setup."I2I Transmission Channel ID");
        HTTPStatusCode := SendReportRequest('GET', Setup."I2I Report Poll Path", ExtraHeaders, false, ReportText, EventID, CorrelationID);
        if HTTPStatusCode = 401 then
            HTTPStatusCode := SendReportRequest('GET', Setup."I2I Report Poll Path", ExtraHeaders, true, ReportText, EventID, CorrelationID);
        if (HTTPStatusCode = 200) and (EventID = '') then
            Error(MissingEventIdErr);
        exit(HTTPStatusCode);
    end;

    procedure AcknowledgeReport(EventID: Text): Integer
    var
        Setup: Record "I2I E-Invoice Setup";
        ExtraHeaders: Dictionary of [Text, Text];
        HTTPStatusCode: Integer;
        ResponseText: Text;
        CorrelationID: Text;
        ResponseEventID: Text;
    begin
        GetSetup(Setup);

        ExtraHeaders.Add('X-EDI-Version', Setup."I2I API Version");
        if Setup."I2I Transmission Channel ID" <> '' then
            ExtraHeaders.Add('X-EDI-ClientTransmissionChannelId', Setup."I2I Transmission Channel ID");

        HTTPStatusCode := SendReportRequest('DELETE', Setup."I2I Acknowledge Path" + EventID, ExtraHeaders, false, ResponseText, ResponseEventID, CorrelationID);
        if HTTPStatusCode = 401 then
            HTTPStatusCode := SendReportRequest('DELETE', Setup."I2I Acknowledge Path" + EventID, ExtraHeaders, true, ResponseText, ResponseEventID, CorrelationID);

        exit(HTTPStatusCode);
    end;

    local procedure SendReportRequest(Method: Text; RelativePath: Text; ExtraHeaders: Dictionary of [Text, Text]; ForceRefresh: Boolean; var ResponseText: Text; var EventID: Text; var CorrelationID: Text): Integer
    var
        Setup: Record "I2I E-Invoice Setup";
        Client: HttpClient;
        HttpRequest: HttpRequestMessage;
        HttpResponse: HttpResponseMessage;
        RequestHeaders: HttpHeaders;
        HeaderKeys: List of [Text];
        HeaderKey: Text;
        HeaderValue: Text;
        HeaderValues: List of [Text];
        CorrelationHeaderValues: List of [Text];
        TokenValue: Text;
    begin
        GetSetup(Setup);
        TokenValue := GetAccessToken(ForceRefresh);

        Client.Timeout := GetRequestTimeout(Setup);
        HttpRequest.Method := Method;
        HttpRequest.SetRequestUri(Setup."I2I Base URL" + RelativePath);
        HttpRequest.GetHeaders(RequestHeaders);
        RequestHeaders.Add('Authorization', 'Bearer ' + TokenValue);

        HeaderKeys := ExtraHeaders.Keys();
        foreach HeaderKey in HeaderKeys do begin
            ExtraHeaders.Get(HeaderKey, HeaderValue);
            RequestHeaders.Add(HeaderKey, HeaderValue);
        end;

        if not Client.Send(HttpRequest, HttpResponse) then
            Error(ConnectionErr);

        HttpResponse.Content.ReadAs(ResponseText);
        EventID := '';
        CorrelationID := '';
        if HttpResponse.Headers().GetValues('X-EDI-EventId', HeaderValues) then
            if HeaderValues.Count() > 0 then
                HeaderValues.Get(1, EventID);
        if HttpResponse.Headers().GetValues('X-EDI-CorrelationId', CorrelationHeaderValues) then
            if CorrelationHeaderValues.Count() > 0 then
                CorrelationHeaderValues.Get(1, CorrelationID);
        exit(HttpResponse.HttpStatusCode());
    end;

    local procedure GetSetup(var Setup: Record "I2I E-Invoice Setup")
    begin
        if not Setup.Get() then
            Error(SetupMissingMsg);
        if Setup.ApplyMissingDefaults() then
            Setup.Modify();
    end;

    local procedure GetRequestTimeout(Setup: Record "I2I E-Invoice Setup"): Duration
    begin
        if Setup."I2I Request Timeout (sec.)" > 0 then
            exit(Setup."I2I Request Timeout (sec.)" * 1000);
        exit(60000);
    end;

    var
        ConnectionErr: Label 'The HTTP request could not be sent.';
        SetupMissingMsg: Label 'E-Invoice setup has not been configured.';
        TokenConnectionErr: Label 'Unable to connect to the token service.';
        TokenRequestFailedErr: Label 'Token request failed. HTTP status: %1. Response: %2', Comment = '%1 = HTTP status code, %2 = response text';
        TokenInvalidJsonErr: Label 'The token service returned an invalid JSON response.';
        TokenMissingAccessErr: Label 'The token response does not contain access_token.';
        TokenMissingExpiresErr: Label 'The token response does not contain expires_in.';
        TestMissingBaseUrlErr: Label 'Fill in the Base URL first.';
        TestMissingClientIdErr: Label 'Fill in the Client ID first.';
        TestMissingSecretErr: Label 'Fill in the Client Secret first.';
        TestConnectionOkMsg: Label 'Connection successful. Infinite accepted the Client ID and Client Secret for the %1 environment.\The access token is valid until %2.', Comment = '%1 = environment, %2 = token expiry';
        MissingEventIdErr: Label 'The report response does not contain an X-EDI-EventId header.';
}