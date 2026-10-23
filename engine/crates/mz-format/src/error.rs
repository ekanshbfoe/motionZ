#[derive(Debug)]
pub enum FormatError {
    /// Not valid JSON, or the wrong shape; `path` is the JSON path where decoding failed.
    Malformed {
        path: String,
        message: String,
    },
    /// Written by a newer app version.
    TooNew {
        found: u32,
        supported: u32,
    },
    /// Missing or invalid `header.format`.
    NoVersion,
    Io(std::io::Error),
    Package(String),
}

impl std::fmt::Display for FormatError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            FormatError::Malformed { path, message } => {
                write!(f, "malformed project at {path}: {message}")
            }
            FormatError::TooNew { found, supported } => {
                write!(f, "project format {found} is newer than this app supports ({supported}); update the app")
            }
            FormatError::NoVersion => f.write_str("project has no format version"),
            FormatError::Io(e) => write!(f, "i/o: {e}"),
            FormatError::Package(m) => write!(f, "package: {m}"),
        }
    }
}

impl std::error::Error for FormatError {}

impl From<std::io::Error> for FormatError {
    fn from(e: std::io::Error) -> Self {
        FormatError::Io(e)
    }
}
