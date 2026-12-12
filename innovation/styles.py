import streamlit as st


CUSTOM_CSS = """
<style>
:root {
    --paper: #f3f1e9;
    --paper-deep: #e8e5db;
    --ink: #1d2a30;
    --muted: #657278;
    --line: #c9cbc3;
    --nav: #202e34;
    --nav-soft: #31434a;
    --rust: #9a4e31;
    --green: #416a56;
    --red: #a13d34;
    --amber: #9b702c;
}

html, body, [data-testid="stAppViewContainer"] {
    background: var(--paper);
    color: var(--ink);
    font-family: Georgia, "Times New Roman", serif;
}

[data-testid="stHeader"] { background: transparent; }

[data-testid="stSidebar"] {
    background: var(--nav);
    border-right: 1px solid #3b4b50;
}

[data-testid="stSidebar"] * { color: #e9e8df; }

[data-testid="stSidebar"] [data-testid="stRadio"] label {
    font-family: "Courier New", monospace;
    font-size: 0.88rem;
}

[data-testid="stSidebar"] [data-testid="stMarkdownContainer"] p {
    color: #c0c9c5;
}

h1, h2, h3, h4 {
    color: var(--ink);
    font-family: Georgia, "Times New Roman", serif;
    letter-spacing: -0.025em;
}

h1 { font-size: clamp(2rem, 3vw, 2.8rem); font-weight: 500; }
h2 { font-size: 1.55rem; font-weight: 500; }
h3 { font-size: 1.15rem; font-weight: 600; }
p, label, li { line-height: 1.45; }

.eyebrow {
    color: var(--rust);
    font: 700 0.72rem "Courier New", monospace;
    letter-spacing: 0.14em;
    text-transform: uppercase;
    margin-bottom: 0.45rem;
}

.small-meta {
    color: var(--muted);
    font: 0.76rem "Courier New", monospace;
    letter-spacing: 0.04em;
}

.section-rule {
    border-top: 1px solid var(--line);
    margin: 0.75rem 0 1rem 0;
}

.kpi-label {
    color: var(--muted);
    font: 700 0.68rem "Courier New", monospace;
    letter-spacing: 0.10em;
    text-transform: uppercase;
}

.kpi-value {
    color: var(--ink);
    font: 500 1.9rem Georgia, "Times New Roman", serif;
    margin-top: 0.18rem;
}

.kpi-note {
    color: var(--muted);
    font: 0.72rem "Courier New", monospace;
    margin-top: 0.15rem;
}

.kpi-block {
    padding: 0.65rem 0.8rem 0.75rem 0;
    border-top: 2px solid var(--ink);
    min-height: 5.4rem;
}

.status-line {
    padding: 0.55rem 0.75rem;
    border-left: 3px solid var(--green);
    background: rgba(65,106,86,0.07);
    color: var(--ink);
    font: 0.82rem "Courier New", monospace;
}

.warning-line {
    padding: 0.55rem 0.75rem;
    border-left: 3px solid var(--amber);
    background: rgba(155,112,44,0.08);
    color: var(--ink);
    font: 0.82rem "Courier New", monospace;
}

.danger-line {
    padding: 0.55rem 0.75rem;
    border-left: 3px solid var(--red);
    background: rgba(161,61,52,0.07);
    color: var(--ink);
    font: 0.82rem "Courier New", monospace;
}

div[data-testid="stMetric"] {
    background: transparent;
    border: 0;
    border-top: 2px solid var(--ink);
    padding: 0.6rem 0.4rem 0.3rem 0;
}

div[data-testid="stMetricLabel"] {
    color: var(--muted);
    font: 700 0.68rem "Courier New", monospace;
    letter-spacing: 0.09em;
    text-transform: uppercase;
}

div[data-testid="stMetricValue"] {
    color: var(--ink);
    font: 500 1.8rem Georgia, "Times New Roman", serif;
}

.stButton > button, .stDownloadButton > button, button[kind="primary"] {
    border-radius: 2px;
    border: 1px solid var(--ink);
    background: var(--ink);
    color: #f4f1e9;
    box-shadow: none;
    font-family: "Courier New", monospace;
    letter-spacing: 0.02em;
    transition: none;
}

.stButton > button:hover, .stDownloadButton > button:hover {
    border-color: var(--rust);
    color: white;
    background: var(--rust);
}

.stTextInput input, .stNumberInput input, .stDateInput input, .stTimeInput input,

.stSelectbox div[data-baseweb="select"] > div, .stTextArea textarea {
    border-radius: 2px;
}

[data-testid="stDataFrame"] { border: 1px solid var(--line); }

[data-testid="stForm"] {
    border: 1px solid var(--line);
    border-radius: 2px;
    padding: 1rem;
    background: rgba(255,255,255,0.22);
}

[data-testid="stExpander"] {
    border: 1px solid var(--line);
    border-radius: 2px;
}

hr { border-color: var(--line); }
code, pre, .stCode {
    font-family: "Courier New", monospace !important;
}

footer { visibility: hidden; }
@media (max-width: 760px) {
    .kpi-block { min-height: auto; }
}
</style>
"""


def apply_styles() -> None:
    """Apply the existing SatTrack theme."""
    st.markdown(CUSTOM_CSS, unsafe_allow_html=True)
