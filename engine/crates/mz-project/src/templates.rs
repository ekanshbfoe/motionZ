//! Your templates (ADR-0022): documents of the `template` kind, kept in the store next to
//! projects and elements, with where each came from recorded in the library index.
//!
//! A template never changes when it is used: using one copies it into a new project.

use std::path::Path;

use mz_model::{Document, ProjectKind};
use serde::{Deserialize, Serialize};

use crate::store::{ProjectStore, StoreError};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum TemplateSource {
    /// Read from a `.mzp` package.
    Imported,
    /// Copied from one of the user's projects.
    Saved,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct TemplateEntry {
    pub source: TemplateSource,
    /// The title of the project a saved template was copied from, at the time.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub from: Option<String>,
    /// Epoch milliseconds.
    pub added_at: i64,
}

impl ProjectStore {
    /// Reads a `.mzp` package into Your templates; returns the template.
    pub fn import_template(&self, path: &Path, now_ms: i64) -> Result<Document, StoreError> {
        let mut doc = self.import_package(path, now_ms)?;
        doc.header.kind = ProjectKind::Template;
        self.save(&doc)?;
        self.remember_template(&doc, TemplateSource::Imported, None, now_ms)?;
        Ok(doc)
    }

    /// Copies a project into Your templates under the same title; returns the template.
    pub fn save_as_template(&self, project_id: &str, now_ms: i64) -> Result<Document, StoreError> {
        let (source, _) = self.open(project_id)?;
        let mut doc = self.duplicate(project_id, &source.header.title, now_ms)?;
        doc.header.kind = ProjectKind::Template;
        self.save(&doc)?;
        let from = Some(source.header.title);
        self.remember_template(&doc, TemplateSource::Saved, from, now_ms)?;
        Ok(doc)
    }

    /// Starts a new project from a template; the template stays as it is.
    pub fn use_template(&self, template_id: &str, now_ms: i64) -> Result<Document, StoreError> {
        let (template, _) = self.open(template_id)?;
        if template.header.kind != ProjectKind::Template {
            return Err(StoreError::NotFound(template_id.to_owned()));
        }
        let mut doc = self.duplicate(template_id, &template.header.title, now_ms)?;
        doc.header.kind = ProjectKind::Project;
        self.save(&doc)?;
        Ok(doc)
    }

    fn remember_template(
        &self,
        doc: &Document,
        source: TemplateSource,
        from: Option<String>,
        now_ms: i64,
    ) -> Result<(), StoreError> {
        let mut lib = self.library();
        lib.templates.insert(
            doc.header.id.to_string(),
            TemplateEntry {
                source,
                from,
                added_at: now_ms,
            },
        );
        self.save_library(&lib)
    }
}

#[cfg(test)]
mod tests {
    use std::fs;

    use super::*;
    use crate::store::tests::{new_project, temp_store};

    #[test]
    fn imported_saved_and_used_templates() {
        let s = temp_store("templates");
        let a = s.create(&new_project("Promo"), 1).unwrap();
        let a = a.header.id.to_string();
        let pkg = s.root().join("promo.mzp");
        s.export_package(&a, &pkg).unwrap();

        let imported = s.import_template(&pkg, 10).unwrap();
        let saved = s.save_as_template(&a, 20).unwrap();
        let (imported, saved) = (imported.header.id.to_string(), saved.header.id.to_string());
        let list = s.list();
        let get = |id: &str| list.iter().find(|p| p.id == id).unwrap().clone();
        let i = get(&imported);
        assert_eq!(i.kind, ProjectKind::Template);
        assert_eq!(
            i.template,
            Some(TemplateEntry {
                source: TemplateSource::Imported,
                from: None,
                added_at: 10
            })
        );
        let v = get(&saved);
        assert_eq!((v.kind, v.title.as_str()), (ProjectKind::Template, "Promo"));
        assert_eq!(v.template.unwrap().from.as_deref(), Some("Promo"));
        assert_eq!(get(&a).template, None);

        // Using a template copies it; the template is untouched.
        let p = s.use_template(&saved, 30).unwrap();
        assert_eq!(p.header.kind, ProjectKind::Project);
        assert_eq!(p.header.title, "Promo");
        assert_eq!(s.open(&saved).unwrap().0.header.kind, ProjectKind::Template);
        assert!(matches!(
            s.use_template(&a, 40),
            Err(StoreError::NotFound(_))
        ));

        // Deleting a template drops its entry.
        s.delete(&imported).unwrap();
        assert!(!s.library().templates.contains_key(&imported));
        fs::remove_dir_all(s.root()).unwrap();
    }

    #[test]
    fn a_template_package_imported_as_a_project_is_a_project() {
        let s = temp_store("template-pkg");
        let a = s.create(&new_project("Reel"), 1).unwrap();
        let t = s.save_as_template(&a.header.id.to_string(), 2).unwrap();
        let pkg = s.root().join("reel.mzp");
        s.export_package(&t.header.id.to_string(), &pkg).unwrap();
        let p = s.import_package(&pkg, 3).unwrap();
        assert_eq!(p.header.kind, ProjectKind::Project);
        fs::remove_dir_all(s.root()).unwrap();
    }
}
