module Ui.Button exposing
    ( Status(..)
    , actionButton
    , linkRowButton
    )

import Css
import Html.Styled as Html exposing (Html)
import Html.Styled.Attributes as Attr
import Html.Styled.Events as Events


type Status
    = Idle
    | Opening
    | Opened
    | Failed


actionButton : { label : String, onClick : msg } -> Html msg
actionButton config =
    Html.button
        [ Attr.type_ "button"
        , Events.onClick config.onClick
        , Attr.css
            [ Css.property "appearance" "none"
            , Css.property "border" "1px solid var(--color-border-primary, rgba(128, 128, 128, 0.25))"
            , Css.property "background" "var(--color-background-secondary, rgba(128, 128, 128, 0.08))"
            , Css.property "color" "var(--color-text-secondary, #5f6368)"
            , Css.borderRadius (Css.px 6)
            , Css.padding2 (Css.px 3) (Css.px 8)
            , Css.fontSize (Css.px 11)
            , Css.cursor Css.pointer
            , Css.hover
                [ Css.property "color" "var(--color-text-primary, #1f1f1f)"
                , Css.property "border-color" "var(--color-border-secondary, rgba(128, 128, 128, 0.45))"
                ]
            ]
        ]
        [ Html.text config.label ]


linkRowButton :
    { title : String
    , location : String
    , dirHint : Maybe String
    , description : Maybe String
    , status : Status
    , onClick : msg
    }
    -> Html msg
linkRowButton config =
    let
        rowStatusStyles =
            case config.status of
                Opened ->
                    [ Css.property "border-color" "var(--color-border-success, #2e7d32)" ]

                Failed ->
                    [ Css.property "border-color" "var(--color-border-danger, #c62828)" ]

                Idle ->
                    []

                Opening ->
                    []

        badgeStatusStyles =
            case config.status of
                Opened ->
                    [ Css.property "color" "var(--color-text-success, #2e7d32)"
                    , Css.property "border-color" "var(--color-border-success, #2e7d32)"
                    ]

                Failed ->
                    [ Css.property "color" "var(--color-text-danger, #c62828)"
                    , Css.property "border-color" "var(--color-border-danger, #c62828)"
                    ]

                Idle ->
                    []

                Opening ->
                    []

        badgeLabel =
            case config.status of
                Idle ->
                    "nvim"

                Opening ->
                    "..."

                Opened ->
                    "opened"

                Failed ->
                    "error"
    in
    Html.button
        [ Attr.type_ "button"
        , Attr.title config.title
        , Events.onClick config.onClick
        , Attr.css
            ([ Css.property "appearance" "none"
             , Css.width (Css.pct 100)
             , Css.displayFlex
             , Css.alignItems Css.center
             , Css.justifyContent Css.spaceBetween
             , Css.property "gap" "10px"
             , Css.textAlign Css.left
             , Css.padding2 (Css.px 6) (Css.px 10)
             , Css.borderRadius (Css.px 8)
             , Css.property "border" "1px solid var(--color-border-primary, rgba(128, 128, 128, 0.22))"
             , Css.property "background" "var(--color-background-secondary, rgba(128, 128, 128, 0.06))"
             , Css.property "color" "inherit"
             , Css.cursor Css.pointer
             , Css.property "transition" "border-color 120ms ease, background 120ms ease"
             , Css.hover
                [ Css.property "border-color" "var(--color-ring-primary, rgba(99, 102, 241, 0.55))"
                , Css.property "background" "var(--color-background-tertiary, rgba(128, 128, 128, 0.12))"
                ]
             ]
                ++ rowStatusStyles
            )
        ]
        [ Html.div
            [ Attr.css
                [ Css.displayFlex
                , Css.flexDirection Css.column
                , Css.minWidth Css.zero
                , Css.property "gap" "2px"
                ]
            ]
            [ Html.div
                [ Attr.css
                    [ Css.displayFlex
                    , Css.alignItems Css.baseline
                    , Css.property "gap" "8px"
                    , Css.minWidth Css.zero
                    ]
                ]
                ([ Html.span
                    [ Attr.css
                        [ Css.property "font-family" "ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace"
                        , Css.fontSize (Css.px 12.5)
                        , Css.fontWeight (Css.int 600)
                        , Css.property "color" "var(--color-text-primary, #1f1f1f)"
                        , Css.whiteSpace Css.noWrap
                        ]
                    ]
                    [ Html.text config.location ]
                 ]
                    ++ (case config.dirHint of
                            Just hint ->
                                [ Html.span
                                    [ Attr.css
                                        [ Css.property "font-family" "ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace"
                                        , Css.fontSize (Css.px 11)
                                        , Css.property "color" "var(--color-text-tertiary, #80868b)"
                                        , Css.overflow Css.hidden
                                        , Css.textOverflow Css.ellipsis
                                        , Css.whiteSpace Css.noWrap
                                        ]
                                    ]
                                    [ Html.text hint ]
                                ]

                            Nothing ->
                                []
                       )
                )
            , case config.description of
                Just desc ->
                    Html.div
                        [ Attr.css
                            [ Css.fontSize (Css.px 12)
                            , Css.property "color" "var(--color-text-secondary, #5f6368)"
                            , Css.overflow Css.hidden
                            , Css.textOverflow Css.ellipsis
                            , Css.whiteSpace Css.noWrap
                            ]
                        ]
                        [ Html.text desc ]

                Nothing ->
                    Html.text ""
            ]
        , Html.span
            [ Attr.css
                ([ Css.flexShrink Css.zero
                 , Css.property "font-family" "ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace"
                 , Css.fontSize (Css.px 11)
                 , Css.padding2 (Css.px 2) (Css.px 7)
                 , Css.borderRadius (Css.px 999)
                 , Css.property "border" "1px solid var(--color-border-primary, rgba(128, 128, 128, 0.25))"
                 , Css.property "color" "var(--color-text-secondary, #5f6368)"
                 , Css.property "background" "var(--color-background-primary, transparent)"
                 ]
                    ++ badgeStatusStyles
                )
            ]
            [ Html.text badgeLabel ]
        ]
