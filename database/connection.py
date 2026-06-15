import oracledb
import streamlit as st

@st.cache_resource
def get_connection():

    return oracledb.connect(
        user="ACCELERATOR_V3",
        password="accelerator123",
        host="localhost",
        port=1521,
        service_name="XEPDB1"
    )