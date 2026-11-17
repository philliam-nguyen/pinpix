import { useState, useEffect, useRef } from "react"
import { useDispatch, useSelector } from "react-redux";
import { useNavigate } from "react-router-dom";
import OpenModalButton from "../../OpenModalButton/OpenModalButton";
import UpdateCollectionModal from "./UpdateCollectionModal";
import { useModal } from "../../../context/Modal";
import { removeCollection } from "../../../redux/collection";

export default function DeleteCollectionModals(  {collection} ) {
    const navigate = useNavigate();
    const dispatch = useDispatch();
    const sessionUser = useSelector(state => state.session.user)
    const [showMenu, setShowMenu] = useState(false);
    const { closeModal } = useModal();
    const ulRef = useRef();

    // * Modal Components
    useEffect(() => {
        if (!showMenu) return;

        const closeMenu = (e) => {
        if (!ulRef.current.contains(e.target)) {
            setShowMenu(false);
        }
        };

        document.addEventListener('click', closeMenu);

        return () => document.removeEventListener("click", closeMenu);
    }, [showMenu]);

    const closeMenu = () => setShowMenu(false);
    // * Modal Components End

    const onClick = async () => {
        // Wait for the delete to commit (the reducer prunes the boards list)
        // before closing and redirecting, so the list renders without the
        // deleted board
        try {
            await dispatch(removeCollection(collection.id))
            closeModal()
            navigate(`/boards/${sessionUser.username}`)
        } catch {
            closeModal()
        }
    }

    return (
        <div className="delete-modal">
            <h1>Are you sure?</h1>
            <OpenModalButton
            buttonText="Cancel"
            onButtonClick={closeMenu}
            modalComponent={<UpdateCollectionModal collection={collection}/>}
            />
            <button onClick={onClick}>Delete</button>
        </div>
    )
}
