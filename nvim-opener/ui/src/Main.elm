port module Main exposing (main)

import Browser
import Css
import Css.Global as Global
import Dict exposing (Dict)
import Html.Styled as Html exposing (Html)
import Html.Styled.Attributes as Attr
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode
import Process
import Task
import Ui.Button as Button


port onPayload : (Encode.Value -> msg) -> Sub msg


port onOpenResult : (Encode.Value -> msg) -> Sub msg


port openInNvim : Encode.Value -> Cmd msg


port refreshHistory : () -> Cmd msg


port clearHistory : () -> Cmd msg


type alias LinkItem =
    { path : String
    , line : Maybe Int
    , endLine : Maybe Int
    , label : Maybe String
    , description : Maybe String
    }


type alias HistoryGroup =
    { timestamp : Maybe String
    , title : Maybe String
    , links : List LinkItem
    }


type Mode
    = Inline (Maybe String) (List LinkItem)
    | Panel (List HistoryGroup)


type alias Model =
    { mode : Mode
    , statuses : Dict String Button.Status
    }


type Msg
    = GotPayload Encode.Value
    | ClickLink String LinkItem
    | GotOpenResult Encode.Value
    | ResetStatus String
    | ClickRefresh
    | ClickClear


main : Program () Model Msg
main =
    Browser.element
        { init = \_ -> ( { mode = Inline Nothing [], statuses = Dict.empty }, Cmd.none )
        , update = update
        , subscriptions = subscriptions
        , view = view >> Html.toUnstyled
        }


subscriptions : Model -> Sub Msg
subscriptions _ =
    Sub.batch
        [ onPayload GotPayload
        , onOpenResult GotOpenResult
        ]


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        GotPayload value ->
            case Decode.decodeValue payloadDecoder value of
                Ok mode ->
                    ( { model | mode = mode }, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        ClickLink key item ->
            let
                req =
                    Encode.object
                        [ ( "id", Encode.string key )
                        , ( "path", Encode.string item.path )
                        , ( "line", Encode.int (Maybe.withDefault 1 item.line) )
                        , ( "endLine"
                          , case item.endLine of
                                Just e ->
                                    Encode.int e

                                Nothing ->
                                    Encode.null
                          )
                        ]
            in
            ( { model | statuses = Dict.insert key Button.Opening model.statuses }
            , openInNvim req
            )

        GotOpenResult value ->
            case Decode.decodeValue openResultDecoder value of
                Ok res ->
                    if res.ok then
                        ( { model | statuses = Dict.insert res.id Button.Opened model.statuses }
                        , Process.sleep 1400 |> Task.perform (\_ -> ResetStatus res.id)
                        )

                    else
                        ( { model | statuses = Dict.insert res.id Button.Failed model.statuses }
                        , Cmd.none
                        )

                Err _ ->
                    ( model, Cmd.none )

        ResetStatus key ->
            let
                next =
                    case Dict.get key model.statuses of
                        Just Button.Opened ->
                            Dict.remove key model.statuses

                        _ ->
                            model.statuses
            in
            ( { model | statuses = next }, Cmd.none )

        ClickRefresh ->
            ( model, refreshHistory () )

        ClickClear ->
            ( model, clearHistory () )


linkItemDecoder : Decoder LinkItem
linkItemDecoder =
    Decode.map5 LinkItem
        (Decode.field "path" Decode.string)
        (Decode.maybe (Decode.field "line" Decode.int))
        (Decode.maybe (Decode.field "endLine" Decode.int))
        (Decode.maybe (Decode.field "label" Decode.string))
        (Decode.maybe (Decode.field "description" Decode.string))


historyGroupDecoder : Decoder HistoryGroup
historyGroupDecoder =
    Decode.map3 HistoryGroup
        (Decode.maybe (Decode.field "timestamp" Decode.string))
        (Decode.maybe (Decode.field "title" Decode.string))
        (Decode.field "links" (Decode.list linkItemDecoder))


payloadDecoder : Decoder Mode
payloadDecoder =
    Decode.maybe (Decode.field "mode" Decode.string)
        |> Decode.andThen
            (\maybeMode ->
                case maybeMode of
                    Just "panel" ->
                        Decode.field "history" (Decode.list historyGroupDecoder)
                            |> Decode.map Panel

                    _ ->
                        Decode.oneOf
                            [ Decode.field "history" (Decode.list historyGroupDecoder)
                                |> Decode.map Panel
                            , Decode.map2 Inline
                                (Decode.maybe (Decode.field "title" Decode.string))
                                (Decode.oneOf
                                    [ Decode.field "links" (Decode.list linkItemDecoder)
                                    , Decode.succeed []
                                    ]
                                )
                            ]
            )


openResultDecoder : Decoder { id : String, ok : Bool }
openResultDecoder =
    Decode.map2 (\id ok -> { id = id, ok = ok })
        (Decode.field "id" Decode.string)
        (Decode.field "ok" Decode.bool)


pathParts : String -> List String
pathParts p =
    String.split "/" p |> List.filter (not << String.isEmpty)


basename : String -> String
basename p =
    pathParts p
        |> List.reverse
        |> List.head
        |> Maybe.withDefault p


parentHint : String -> Maybe String
parentHint p =
    let
        parts =
            pathParts p

        len =
            List.length parts
    in
    if len <= 1 then
        Nothing

    else
        let
            start =
                max 0 (len - 3)

            hint =
                parts
                    |> List.drop start
                    |> List.take (len - 1 - start)
                    |> String.join "/"
        in
        if String.isEmpty hint then
            Nothing

        else
            Just hint


formatLoc : LinkItem -> String
formatLoc item =
    let
        name =
            Maybe.withDefault (basename item.path) item.label
    in
    case item.line of
        Just l ->
            if l > 0 then
                case item.endLine of
                    Just e ->
                        if e > l then
                            name ++ ":" ++ String.fromInt l ++ "-" ++ String.fromInt e

                        else
                            name ++ ":" ++ String.fromInt l

                    Nothing ->
                        name ++ ":" ++ String.fromInt l

            else
                name

        Nothing ->
            name


viewGlobalStyles : Html msg
viewGlobalStyles =
    Global.global
        [ Global.everything
            [ Css.boxSizing Css.borderBox ]
        , Global.html
            [ Css.margin Css.zero
            , Css.padding Css.zero
            , Css.backgroundColor Css.transparent
            , Css.property "color" "var(--color-text-primary, #1f1f1f)"
            , Css.property "font-family" "var(--font-sans, system-ui, -apple-system, sans-serif)"
            , Css.fontSize (Css.px 13)
            , Css.lineHeight (Css.num 1.4)
            ]
        , Global.body
            [ Css.margin Css.zero
            , Css.padding Css.zero
            , Css.backgroundColor Css.transparent
            ]
        ]


viewLinkList : String -> Dict String Button.Status -> List LinkItem -> Html Msg
viewLinkList prefix statuses links =
    Html.div
        [ Attr.css
            [ Css.displayFlex
            , Css.flexDirection Css.column
            , Css.property "gap" "4px"
            ]
        ]
        (List.indexedMap
            (\idx item ->
                let
                    key =
                        prefix ++ ":" ++ String.fromInt idx

                    status =
                        Dict.get key statuses |> Maybe.withDefault Button.Idle
                in
                Button.linkRowButton
                    { title = item.path
                    , location = formatLoc item
                    , dirHint = parentHint item.path
                    , description = item.description
                    , status = status
                    , onClick = ClickLink key item
                    }
            )
            links
        )


viewEmpty : String -> Html msg
viewEmpty text =
    Html.div
        [ Attr.css
            [ Css.fontSize (Css.px 12)
            , Css.property "color" "var(--color-text-tertiary, #80868b)"
            , Css.padding2 (Css.px 8) (Css.px 4)
            ]
        ]
        [ Html.text text ]


viewInline : Maybe String -> List LinkItem -> Dict String Button.Status -> Html Msg
viewInline maybeTitle links statuses =
    Html.div
        [ Attr.css
            [ Css.displayFlex
            , Css.flexDirection Css.column
            , Css.property "gap" "6px"
            , Css.padding2 (Css.px 2) Css.zero
            ]
        ]
        ((case maybeTitle of
            Just title ->
                [ Html.div
                    [ Attr.css
                        [ Css.displayFlex
                        , Css.alignItems Css.center
                        , Css.justifyContent Css.spaceBetween
                        , Css.padding2 Css.zero (Css.px 2)
                        ]
                    ]
                    [ Html.span
                        [ Attr.css
                            [ Css.fontSize (Css.px 12)
                            , Css.fontWeight (Css.int 600)
                            , Css.property "color" "var(--color-text-secondary, #5f6368)"
                            ]
                        ]
                        [ Html.text title ]
                    ]
                ]

            Nothing ->
                []
         )
            ++ [ if List.isEmpty links then
                    viewEmpty "No links."

                 else
                    viewLinkList "inline" statuses links
               ]
        )


viewPanel : List HistoryGroup -> Dict String Button.Status -> Html Msg
viewPanel history statuses =
    Html.div
        [ Attr.css
            [ Css.displayFlex
            , Css.flexDirection Css.column
            , Css.property "gap" "6px"
            , Css.padding (Css.px 12)
            , Css.minHeight (Css.vh 100)
            , Css.property "background" "var(--color-background-primary, transparent)"
            ]
        ]
        [ Html.div
            [ Attr.css
                [ Css.displayFlex
                , Css.alignItems Css.center
                , Css.justifyContent Css.spaceBetween
                , Css.property "gap" "8px"
                , Css.padding2 Css.zero (Css.px 2)
                ]
            ]
            [ Html.span
                [ Attr.css
                    [ Css.fontSize (Css.px 12)
                    , Css.fontWeight (Css.int 600)
                    , Css.property "color" "var(--color-text-secondary, #5f6368)"
                    ]
                ]
                [ Html.text "Neovim Links" ]
            , Html.div
                [ Attr.css
                    [ Css.displayFlex
                    , Css.property "gap" "6px"
                    ]
                ]
                [ Button.actionButton { label = "Refresh", onClick = ClickRefresh }
                , Button.actionButton { label = "Clear", onClick = ClickClear }
                ]
            ]
        , if List.isEmpty history then
            viewEmpty "No recent Neovim links yet."

          else
            Html.div
                [ Attr.css
                    [ Css.displayFlex
                    , Css.flexDirection Css.column
                    , Css.property "gap" "12px"
                    ]
                ]
                (List.indexedMap
                    (\gIdx group ->
                        let
                            heading =
                                case group.title of
                                    Just t ->
                                        Just t

                                    Nothing ->
                                        group.timestamp
                        in
                        Html.div
                            [ Attr.css
                                [ Css.displayFlex
                                , Css.flexDirection Css.column
                                , Css.property "gap" "4px"
                                ]
                            ]
                            ((case heading of
                                Just h ->
                                    [ Html.div
                                        [ Attr.css
                                            [ Css.fontSize (Css.px 11)
                                            , Css.fontWeight (Css.int 600)
                                            , Css.property "color" "var(--color-text-tertiary, #80868b)"
                                            , Css.padding2 Css.zero (Css.px 2)
                                            ]
                                        ]
                                        [ Html.text h ]
                                    ]

                                Nothing ->
                                    []
                             )
                                ++ [ viewLinkList ("g" ++ String.fromInt gIdx) statuses group.links ]
                            )
                    )
                    history
                )
        ]


view : Model -> Html Msg
view model =
    Html.div []
        [ viewGlobalStyles
        , case model.mode of
            Inline title links ->
                viewInline title links model.statuses

            Panel history ->
                viewPanel history model.statuses
        ]
