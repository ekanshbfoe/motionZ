//! Projects and editing sessions (spec 04, 08, 11; ADR-0010).
//!
//! - [`store::ProjectStore`] owns a user's project directory: `projects/<id>/project.json` plus a
//!   small `summary.json` for fast listing, and a content-addressed `media/` store shared by the
//!   user's projects.
//! - [`session::Session`] is one open project: the [`mz_edit::Editor`], autosave, media import
//!   and every edit command the UI can issue.
//! - [`view`] turns the document into compact snapshots for the UI.

pub mod effects;
pub mod session;
pub mod starters;
pub mod store;
pub mod style;
pub mod view;

pub use session::{Session, SessionError};
pub use store::{NewProject, ProjectStore, ProjectSummary};
