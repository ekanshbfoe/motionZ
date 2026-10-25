//! The local library index (ADR-0020): groups of projects, kept in `<root>/library.json`.
//!
//! Groups organise projects on this device only. Packages do not carry them, so a project keeps
//! its group through edits, duplicates of it start ungrouped, and deleting a group or a project
//! only touches this index.

use std::collections::BTreeMap;
use std::fs;

use mz_format::fsio::atomic_write;
use mz_model::Id;
use serde::{Deserialize, Serialize};

use crate::store::{ProjectStore, StoreError};
use crate::templates::TemplateEntry;

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Group {
    pub id: String,
    pub name: String,
    /// Epoch milliseconds.
    pub created_at: i64,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Library {
    #[serde(default)]
    pub groups: Vec<Group>,
    /// Project id → group id.
    #[serde(default)]
    pub members: BTreeMap<String, String>,
    /// Template id → where it came from (ADR-0022).
    #[serde(default)]
    pub templates: BTreeMap<String, TemplateEntry>,
}

impl Library {
    pub fn group_of(&self, project_id: &str) -> Option<&str> {
        self.members.get(project_id).map(String::as_str)
    }
}

impl ProjectStore {
    fn library_path(&self) -> std::path::PathBuf {
        self.root().join("library.json")
    }

    /// The library index; a missing or unreadable file is an empty library.
    pub fn library(&self) -> Library {
        fs::read(self.library_path())
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_default()
    }

    pub(crate) fn save_library(&self, lib: &Library) -> Result<(), StoreError> {
        fs::create_dir_all(self.root())?;
        let bytes = serde_json::to_vec_pretty(lib).expect("library serialises");
        atomic_write(&self.library_path(), &bytes)?;
        Ok(())
    }

    pub fn create_group(&self, name: &str, now_ms: i64) -> Result<Group, StoreError> {
        let mut lib = self.library();
        let g = Group {
            id: Id::new().to_string(),
            name: name.trim().to_owned(),
            created_at: now_ms,
        };
        lib.groups.push(g.clone());
        self.save_library(&lib)?;
        Ok(g)
    }

    pub fn rename_group(&self, group_id: &str, name: &str) -> Result<(), StoreError> {
        let mut lib = self.library();
        let g = lib
            .groups
            .iter_mut()
            .find(|g| g.id == group_id)
            .ok_or_else(|| StoreError::NotFound(group_id.to_owned()))?;
        g.name = name.trim().to_owned();
        self.save_library(&lib)
    }

    /// Removes the group; its projects become ungrouped.
    pub fn delete_group(&self, group_id: &str) -> Result<(), StoreError> {
        let mut lib = self.library();
        let before = lib.groups.len();
        lib.groups.retain(|g| g.id != group_id);
        if lib.groups.len() == before {
            return Err(StoreError::NotFound(group_id.to_owned()));
        }
        lib.members.retain(|_, g| g != group_id);
        self.save_library(&lib)
    }

    /// Puts a project in a group, or takes it out with `None`.
    pub fn assign_group(&self, project_id: &str, group_id: Option<&str>) -> Result<(), StoreError> {
        if !self.project_dir(project_id).exists() {
            return Err(StoreError::NotFound(project_id.to_owned()));
        }
        let mut lib = self.library();
        match group_id {
            Some(g) => {
                if !lib.groups.iter().any(|x| x.id == g) {
                    return Err(StoreError::NotFound(g.to_owned()));
                }
                lib.members.insert(project_id.to_owned(), g.to_owned());
            }
            None => {
                lib.members.remove(project_id);
            }
        }
        self.save_library(&lib)
    }

    /// Drops a deleted project or template from the index.
    pub(crate) fn forget_member(&self, project_id: &str) -> Result<(), StoreError> {
        let mut lib = self.library();
        let member = lib.members.remove(project_id).is_some();
        if lib.templates.remove(project_id).is_some() || member {
            self.save_library(&lib)?;
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::tests::{new_project, temp_store};

    #[test]
    fn groups_hold_projects_and_survive_restarts() {
        let s = temp_store("groups");
        assert_eq!(s.library(), Library::default());
        let a = s
            .create(&new_project("A"), 1)
            .unwrap()
            .header
            .id
            .to_string();
        let b = s
            .create(&new_project("B"), 2)
            .unwrap()
            .header
            .id
            .to_string();
        let g = s.create_group("  Client work ", 10).unwrap();
        assert_eq!(g.name, "Client work");
        s.assign_group(&a, Some(&g.id)).unwrap();
        s.assign_group(&b, Some(&g.id)).unwrap();
        s.rename_group(&g.id, "Clients").unwrap();

        // A fresh store over the same folder reads the same index.
        let again = ProjectStore::new(s.root(), "dev-1");
        let lib = again.library();
        assert_eq!(lib.groups[0].name, "Clients");
        assert_eq!(lib.group_of(&a), Some(g.id.as_str()));

        s.assign_group(&a, None).unwrap();
        assert_eq!(s.library().group_of(&a), None);
        s.delete(&b).unwrap();
        assert!(
            s.library().members.is_empty(),
            "deleted projects leave the index"
        );
        fs::remove_dir_all(s.root()).unwrap();
    }

    #[test]
    fn deleting_a_group_ungroups_its_projects_and_bad_ids_are_rejected() {
        let s = temp_store("groups-del");
        let a = s
            .create(&new_project("A"), 1)
            .unwrap()
            .header
            .id
            .to_string();
        let g = s.create_group("Reels", 1).unwrap();
        s.assign_group(&a, Some(&g.id)).unwrap();
        s.delete_group(&g.id).unwrap();
        let lib = s.library();
        assert!(lib.groups.is_empty() && lib.members.is_empty());
        assert!(matches!(
            s.assign_group(&a, Some("nope")),
            Err(StoreError::NotFound(_))
        ));
        assert!(matches!(
            s.assign_group("ghost", None),
            Err(StoreError::NotFound(_))
        ));
        assert!(matches!(
            s.delete_group(&g.id),
            Err(StoreError::NotFound(_))
        ));
        // A corrupt index reads as empty instead of failing the Projects tab.
        fs::write(s.root().join("library.json"), b"{nope").unwrap();
        assert_eq!(s.library(), Library::default());
        fs::remove_dir_all(s.root()).unwrap();
    }
}
